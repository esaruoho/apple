// SayTVServer — the app's ear: a tiny HTTP listener (Network framework) that is
// also advertised over Bonjour as _saytv._tcp, so the Mac finds the TV by itself.
// tvOS apps get no microphone, so the word arrives here from whoever heard it.
//
// FEATURE-CARD >> features/saytv.feature
import Foundation
import Network

final class SayTVServer {
    static let port: UInt16 = 8765
    static let serviceType = "_saytv._tcp"

    private var listener: NWListener?
    /// Called on the main queue with the raw request; returns the raw response.
    var onRequest: ((String) -> String)?
    /// Called on the main queue with a plain-language status line.
    var onStatus: ((String) -> Void)?

    func start() {
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            #if os(macOS)
            // The Mac app only takes words from this Mac (the saytv command), so it stays on
            // loopback and does not advertise: no "find devices on local networks" prompt.
            params.requiredInterfaceType = .loopback
            #endif
            let l = try NWListener(using: params, on: NWEndpoint.Port(rawValue: SayTVServer.port)!)
            #if os(tvOS)
            l.service = NWListener.Service(type: SayTVServer.serviceType)
            #endif
            l.stateUpdateHandler = { [weak self] state in
                DispatchQueue.main.async {
                    switch state {
                    case .ready: self?.onStatus?("listening on port \(SayTVServer.port)")
                    case .failed(let e): self?.onStatus?("listener failed: \(e.localizedDescription)")
                    case .waiting(let e): self?.onStatus?("waiting: \(e.localizedDescription)")
                    default: break
                    }
                }
            }
            l.newConnectionHandler = { [weak self] conn in self?.serve(conn) }
            l.start(queue: .global(qos: .userInitiated))
            listener = l
        } catch {
            onStatus?("could not listen: \(error.localizedDescription)")
        }
    }

    private func serve(_ conn: NWConnection) {
        conn.start(queue: .global(qos: .userInitiated))
        conn.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            let raw = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            DispatchQueue.main.async {
                let reply = self?.onRequest?(raw) ?? SayHTTP.response("{}")
                conn.send(content: reply.data(using: .utf8), completion: .contentProcessed { _ in conn.cancel() })
            }
        }
    }
}

#if os(macOS)
/// The Mac app's link to SayTV apps running on Apple TVs: finds them by Bonjour
/// (_saytv._tcp) on whatever network the Mac is on, and sends each one the picture.
final class SayTVRelay {
    private var browser: NWBrowser?
    private(set) var tvs: [NWEndpoint] = []
    /// Called on the main queue when the set of TVs changes, with their names.
    var onChange: (([String]) -> Void)?

    func start() {
        let b = NWBrowser(for: .bonjour(type: SayTVServer.serviceType, domain: nil), using: .tcp)
        b.browseResultsChangedHandler = { [weak self] results, _ in
            let endpoints = results.map(\.endpoint)
            let names: [String] = endpoints.compactMap {
                if case let .service(name, _, _, _) = $0 { return name } else { return nil }
            }
            DispatchQueue.main.async {
                self?.tvs = endpoints
                self?.onChange?(names)
            }
        }
        b.start(queue: .global(qos: .utility))
        browser = b
    }

    /// Send one request path (e.g. SayState.setPath) to every TV.
    func send(_ path: String) {
        for tv in tvs {
            let conn = NWConnection(to: tv, using: .tcp)
            conn.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let req = "GET \(path) HTTP/1.1\r\nHost: saytv\r\nConnection: close\r\n\r\n"
                    conn.send(content: req.data(using: .utf8), completion: .contentProcessed { _ in
                        conn.receive(minimumIncompleteLength: 1, maximumLength: 2048) { _, _, _, _ in conn.cancel() }
                    })
                case .failed, .cancelled: conn.cancel()
                default: break
                }
            }
            conn.start(queue: .global(qos: .userInitiated))
        }
    }
}
#endif

