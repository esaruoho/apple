import Cocoa
// tabgroup-ax: drive Safari's Tab Group picker through the accessibility API. No keystrokes.
//   windows                  UUID \t active group \t title
//   menu  <windowUUID>       list the picker's items, then cancel it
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
func active(_ w:AXUIElement)->String{guard let p=picker(w) else{return "?"};let i=str(p,"AXIdentifier");guard let r=i.range(of:"TabGroup=") else{return ""};let s=String(i[r.upperBound...]);return s.removingPercentEncoding ?? s}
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
  let w=find(A[2]); guard let p=picker(w) else{die("no Tab Group picker in that window's toolbar")}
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
  while Date()<end{ if active(w)==A[3]{print(A[3]);exit(0)};usleep(100000)}
  die("pressed, but the window still shows '\(active(w))'",7)
default: die("windows | menu <uuid> | open <uuid> <group>")}
