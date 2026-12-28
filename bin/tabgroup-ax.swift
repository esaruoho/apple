import Cocoa
// tabgroup-ax: drive Safari's Tab Group picker through the accessibility API. No keystrokes.
//   windows                  UUID \t active group \t title
//   menu  <windowUUID>       list the picker's items, then cancel it
//   create <windowUUID> <name>        new empty group, named in the sidebar
//   open  <windowUUID> <group name>   switch that window to the group, verify
func attr(_ e:AXUIElement,_ k:String)->Any?{var v:CFTypeRef?;return AXUIElementCopyAttributeValue(e,k as CFString,&v) == .success ? v : nil}
func str(_ e:AXUIElement,_ k:String)->String{attr(e,k) as? String ?? ""}
func kids(_ e:AXUIElement)->[AXUIElement]{attr(e,"AXChildren") as? [AXUIElement] ?? []}
func die(_ m:String,_ c:Int32=1)->Never{FileHandle.standardError.write((m+"\n").data(using:.utf8)!);exit(c)}
guard AXIsProcessTrusted() else{die("no Accessibility permission for this terminal (System Settings > Privacy & Security > Accessibility)",3)}
guard let app=NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.Safari").first else{die("Safari is not running",4)}
let ax=AXUIElementCreateApplication(app.processIdentifier)
AXUIElementSetMessagingTimeout(ax,3)
func windows()->[AXUIElement]{(attr(ax,"AXWindows") as? [AXUIElement] ?? []).filter{str($0,"AXIdentifier").hasPrefix("SafariWindow")}}
func uuid(_ w:AXUIElement)->String{let i=str(w,"AXIdentifier");guard let r=i.range(of:"UUID=") else{return ""};return String(i[r.upperBound...].prefix(36))}
func picker(_ w:AXUIElement)->AXUIElement?{
  for t in kids(w) where str(t,"AXRole")=="AXToolbar"{
    var q=kids(t)
    while !q.isEmpty{let e=q.removeFirst();if str(e,"AXIdentifier").hasPrefix("TabGroupPickerButton"){return e};q+=kids(e)}
  };return nil}
// With the sidebar open there is no picker button: the groups are rows of the sidebar's outline instead.
func sidebar(_ w:AXUIElement)->AXUIElement?{
  for s in kids(w) where str(s,"AXRole")=="AXSplitGroup"{ for a in kids(s){ if let o=kids(a).first(where:{str($0,"AXIdentifier")=="LibraryView"}){return o} } }
  return nil}
func groupName(_ row:AXUIElement)->String?{
  guard let c=kids(row).first else{return nil}; let d=str(c,"AXDescription")
  guard let r=d.range(of:#", Tab Group with \d+ Tabs?$"#,options:.regularExpression) else{return nil}; return String(d[..<r.lowerBound])}
func named(_ w:AXUIElement,_ id:String)->AXUIElement?{
  for t in kids(w) where str(t,"AXRole")=="AXToolbar"{ var q=kids(t); while !q.isEmpty{let e=q.removeFirst();if str(e,"AXIdentifier")==id{return e};q+=kids(e)} }
  return nil}
func active(_ w:AXUIElement)->String{guard let p=picker(w) else{
    guard let o=sidebar(w) else{return "?"}
    let n=(attr(o,"AXSelectedRows") as? [AXUIElement])?.first.flatMap(groupName) ?? ""; return n=="Default" ? "" : n};let i=str(p,"AXIdentifier");guard let r=i.range(of:"TabGroup=") else{return ""};let s=String(i[r.upperBound...]);return s.removingPercentEncoding ?? s}
func find(_ u:String)->AXUIElement{guard let w=windows().first(where:{uuid($0)==u}) else{die("no Safari window \(u)")};return w}
func menu(of p:AXUIElement)->AXUIElement?{
  let end=Date().addingTimeInterval(4)
  while Date()<end{ if let m=kids(p).first(where:{str($0,"AXRole")=="AXMenu"}){return m}
    if let m=kids(ax).first(where:{str($0,"AXRole")=="AXMenu"}){return m}
    usleep(60000)}
  return nil}
let A=CommandLine.arguments
switch A.count>1 ? A[1] : ""{
case "windows": for w in windows(){print(uuid(w),active(w),str(w,"AXTitle"),separator:"\t")}
case "menu","open":
  guard A.count > (A[1]=="open" ? 3 : 2) else{die("usage")}
  let w=find(A[2])
  // An open sidebar replaces the picker. Hide it in this window for the switch, then show it again.
  var side:AXUIElement?
  if picker(w)==nil, A[1]=="open", sidebar(w) != nil, let b=named(w,"SidebarButton"){
    side=b; AXUIElementPerformAction(b,"AXPress" as CFString)
    let end=Date().addingTimeInterval(4); while Date()<end && picker(w)==nil{usleep(80000)} }
  guard let p=picker(w) else{die("no Tab Group picker in that window's toolbar")}
  // AXPress blocks while the menu is tracking, so press from another thread.
  DispatchQueue.global().async{AXUIElementPerformAction(p,"AXPress" as CFString)}
  guard let m=menu(of:p) else{die("picker menu did not appear",5)}
  let items=kids(m)
  if A[1]=="menu"{ for i in items{print(str(i,"AXTitle"),str(i,"AXIdentifier"),attr(i,"AXEnabled") as? Bool ?? false,kids(i).count,separator:"\t")}
    AXUIElementPerformAction(m,"AXCancel" as CFString); usleep(300000); exit(0)}
  let hit=items.filter{str($0,"AXTitle")==A[3]}
  guard hit.count==1 else{AXUIElementPerformAction(m,"AXCancel" as CFString);usleep(300000);die(hit.isEmpty ? "no group named \(A[3]) in the picker" : "\(hit.count) picker items are named \(A[3]); rename one",6)}
  AXUIElementPerformAction(hit[0],"AXPress" as CFString)
  let end=Date().addingTimeInterval(8)
  while Date()<end{ if active(w)==A[3]{print(A[3]);if side != nil,let b=named(w,"SidebarButton"){AXUIElementPerformAction(b,"AXPress" as CFString)};exit(0)};usleep(100000)}
  die("pressed, but the window still shows '\(active(w))'",7)
case "create":
  guard A.count>3 else{die("usage")}
  let w=find(A[2]); let hidden=sidebar(w)==nil
  func wait(_ s:Double,_ f:()->Bool)->Bool{let e=Date().addingTimeInterval(s);while Date()<e{if f(){return true};usleep(60000)};return f()}
  func toggle(){if let b=named(w,"SidebarButton"){AXUIElementPerformAction(b,"AXPress" as CFString)}}
  if hidden{toggle(); guard wait(4,{sidebar(w) != nil}) else{die("the sidebar did not open",5)}}
  guard let b=named(w,"NewTabGroupButton") else{die("no New Tab Group button in that window",5)}
  DispatchQueue.global().async{AXUIElementPerformAction(b,"AXPress" as CFString)}
  guard let m=menu(of:b) else{die("the New Tab Group menu did not open",5)}
  guard let i=kids(m).first(where:{str($0,"AXIdentifier")=="NewEmptyTabGroupMenuItem"}) else{AXUIElementPerformAction(m,"AXCancel" as CFString);usleep(300000);die("no New Empty Tab Group in the menu",6)}
  AXUIElementPerformAction(i,"AXPress" as CFString)
  func editing(_ e:AXUIElement,_ n:Int=0)->AXUIElement?{
    if str(e,"AXRole")=="AXTextField",attr(e,"AXFocused") as? Bool==true{return e}
    if n<4{for c in kids(e){if let r=editing(c,n+1){return r}}}; return nil}
  var f:AXUIElement?
  _=wait(6){ for row in (sidebar(w).flatMap{attr($0,"AXRows") as? [AXUIElement]} ?? []){if let t=editing(row){f=t;return true}};return false}
  guard let t=f else{die("the group was made, but its name could not be edited; it is called '\(active(w))'",7)}
  AXUIElementSetAttributeValue(t,"AXValue" as CFString,A[3] as CFString); AXUIElementPerformAction(t,"AXConfirm" as CFString)
  let ok=wait(5){active(w)==A[3]}
  if hidden{toggle()}
  if ok{print(A[3])}else{die("the group was made, but it is called '\(active(w))'",7)}
case "move":
  // move <uuid> <group> [front index]   stdin: index<TAB>title per line (1 = leftmost), highest index first.
  // Uses Safari's own Move to Tab Group, so the tab keeps its history and is not reloaded.
  guard A.count>3 else{die("usage")}
  let w=find(A[2])
  let holder=kids(w).first{str($0,"AXIdentifier").hasPrefix("TabBar?")}
  func bar()->[AXUIElement]{ guard let b=holder else{return []}; return kids(b) }   // one call; every child is a tab
  func px(_ e:AXUIElement)->Double{var p=CGPoint.zero;if let v=attr(e,"AXPosition"){AXValueGetValue(v as! AXValue,.cgPoint,&p)};return Double(p.x)}
  // Safari counts pinned tabs first. AX lists the others first, then the pinned ones, then the tab in front,
  // wherever that one really sits; its place comes in as the 4th argument.
  var front=A.count>4 ? Int(A[4]) ?? 0 : 0
  func fresh()->[AXUIElement]{
    var pins=[AXUIElement](),mid=[AXUIElement](),act:AXUIElement?
    for t in bar(){let i=str(t,"AXIdentifier"); if i.contains("isActive=true"){act=t}else if i.contains("isPinned=true"){pins.append(t)}else{mid.append(t)}}
    if mid.count>1,px(mid.first!)>px(mid.last!){mid.reverse()}
    var o=pins+mid; if let t=act{o.insert(t,at:front>0 ? min(front-1,o.count) : o.count)}
    return o}
  var tabs=fresh(); if tabs.count<2{die("no tab bar",5)}
  while let line=readLine(){
    let f=line.split(separator:"\t",maxSplits:1,omittingEmptySubsequences:false).map(String.init)
    guard let i=Int(f[0]),i>=1,i<=tabs.count else{print("skip\t\(line)\tindex");continue}
    let t=tabs[i-1]
    let shown=str(t,"AXTitle")      // the tab bar drops a leading "The" or "Dr."
    if shown != f[1] && !(shown.count>5 && f[1].hasSuffix(shown)){print("skip\t\(i)\ttitle is '\(str(t,"AXTitle"))'");fflush(stdout);continue}
    if str(t,"AXIdentifier").contains("isPinned=true"){print("skip\t\(i)\tpinned");continue}
    var m:AXUIElement?
    for _ in 0..<4 where m==nil {
    DispatchQueue.global().async{AXUIElementPerformAction(t,"AXShowMenu" as CFString)}
    let end=Date().addingTimeInterval(1)
    while Date()<end && m==nil{ m=kids(t).first{str($0,"AXRole")=="AXMenu"} ?? kids(w).first{str($0,"AXRole")=="AXMenu"} ?? kids(ax).first{str($0,"AXRole")=="AXMenu"}; if m==nil{usleep(15000)}}
    }
    guard let mm=m else{die("tab menu did not open at \(i)",5)}
    let sub=kids(mm).first{str($0,"AXIdentifier")=="MoveToTabGroupContextMenuItem"}.flatMap{kids($0).first}
    let hit=(sub.map(kids) ?? []).filter{str($0,"AXIdentifier")=="MoveTabTo\(A[3])TabGroupMenuItem"}
    guard hit.count==1 else{AXUIElementPerformAction(mm,"AXCancel" as CFString);usleep(300000);die("\(hit.count) groups named \(A[3]) in the menu",6)}
    AXUIElementPerformAction(hit[0],"AXPress" as CFString)
    let n=tabs.count; let e2=Date().addingTimeInterval(5); var ok=false
    while Date()<e2{ if bar().count==n-1{ok=true;break};usleep(20000)}
    if !ok{die("tab \(i) did not leave",7)}
    if i<front{front-=1}; usleep(60000); tabs=fresh(); print("moved\t\(i)\t\(f[1])"); fflush(stdout)
  }
default: die("windows | menu <uuid> | open <uuid> <group>")}
