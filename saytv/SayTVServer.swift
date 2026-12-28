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
