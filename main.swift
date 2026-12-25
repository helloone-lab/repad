import Cocoa
import Network
import CryptoKit
import CoreImage

func randomBytes() -> Data { Data((0..<32).map { _ in UInt8.random(in: 0...255) }) }
let secret = randomBytes()
let status = NSTextField(labelWithString:"等待扫码")
var active: Peer?
var peers = Set<ObjectIdentifier>()
var dragging = false
var moveCount = 0, scrollCount = 0
var directMoves = 0, failures = 0
var lastMotion = "等待滑动"
#if !TEST
func numbersActive() -> Bool {
    NSWorkspace.shared.frontmostApplication?.bundleIdentifier?.lowercased() == "com.apple.numbers" && compatibility.state == .on
}
#endif
var lastButton = "等待点击"
var lastButtonTime = Date.distantPast
var clickCount = 0
#if TEST
var mouseTypes: [CGEventType] = []
#endif
func mouse(_ type:CGEventType, _ point:CGPoint, _ button:CGMouseButton = .left) {
    guard let event = CGEvent(mouseEventSource:nil, mouseType:type, mouseCursorPosition:point, mouseButton:button) else {
        failures += 1
        return
    }
#if TEST
    event.flags = [.maskControl, .maskCommand]
#endif
    // A trackpad tap is a standalone click, even after a shortcut.
    event.flags = []
    event.setIntegerValueField(.mouseEventClickState, value: 1)
    if type == .leftMouseDown || type == .rightMouseDown {
        clickCount += 1
        lastButtonTime = Date()
        lastButton = button == .right ? "右键" : "左键"
    }
#if TEST
    precondition(event.flags.isEmpty)
    precondition(event.getIntegerValueField(.mouseEventButtonNumber) == Int64(button.rawValue))
    mouseTypes.append(event.type)
#else
    event.post(tap:.cghidEventTap)
#endif
}
// Fixed actions only. The peer cannot specify arbitrary keys or modifiers.
let shortcuts: [String:(CGKeyCode,CGEventFlags,String)] = [
    "zoomIn":(24,.maskCommand,"放大"), "zoomOut":(27,.maskCommand,"缩小"),
    "back":(33,.maskCommand,"后退"), "forward":(30,.maskCommand,"前进"),
    "leftSpace":(123,.maskControl,"左侧桌面"), "rightSpace":(124,.maskControl,"右侧桌面"),
    "mission":(126,.maskControl,"调度中心"), "desktop":(103,[],"显示桌面")
]
#if TEST
var tested = Set<String>()
#endif
let missionURL = URL(fileURLWithPath:"/System/Applications/Mission Control.app")
var missionCount = 0
var missionResult = "等待四指上滑"
func launchMission() -> Bool {
    missionCount += 1
    let number = missionCount
    missionResult = "已收到，正在调用"
    guard Bundle(url:missionURL)?.bundleIdentifier == "com.apple.exposelauncher" else {
        missionResult = "未找到系统应用，尝试 Control ↑"
        return false
    }
#if TEST
    tested.insert("mission")
#else
    NSWorkspace.shared.openApplication(at:missionURL,configuration:NSWorkspace.OpenConfiguration()) { running,error in
        DispatchQueue.main.async {
            guard number == missionCount else {return}
            if let error {
                missionResult = "调用失败（\((error as NSError).code)）"
                failures += 1
            } else {
                missionResult = "系统已接受启动请求"
            }
        }
    }
#endif
    return true
}
func shortcut(_ name:String) -> Bool {
    guard let (key,flags,title) = shortcuts[name] else {return false}
    if name == "mission" {
        if dragging {input("up")}
        if launchMission() {return true}
    }
    let switchingSpace = name == "leftSpace" || name == "rightSpace"
    if switchingSpace && dragging { input("up") }
    guard !dragging else {return true}
    lastMotion = title
    let events = [true,false].compactMap { CGEvent(keyboardEventSource:nil,virtualKey:key,keyDown:$0) }
    guard events.count == 2 else {failures += 1;return true}
    for (i,event) in events.enumerated() {
        // Physical arrow keys carry both extended-key flags on macOS.
        event.flags = switchingSpace ? [.maskControl, .maskNumericPad, .maskSecondaryFn] : flags
#if TEST
        if switchingSpace {
            precondition(event.flags.contains([.maskControl, .maskNumericPad, .maskSecondaryFn]))
        }
        precondition(event.getIntegerValueField(.keyboardEventKeycode)==Int64(key))
        precondition(event.type == (i==0 ? .keyDown : .keyUp))
#else
        event.post(tap:.cghidEventTap)
#endif
    }
#if TEST
    tested.insert(name)
#endif
    return true
}

import AudioToolbox

func outputLevel(set target:Int? = nil) -> Int? {
    var device:AudioDeviceID=0
    var size=UInt32(MemoryLayout<AudioDeviceID>.size)
    var addr=AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyDefaultOutputDevice,mScope:kAudioObjectPropertyScopeGlobal,mElement:kAudioObjectPropertyElementMain)
    guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),&addr,0,nil,&size,&device)==noErr,device != 0 else {return nil}
    addr.mSelector=kAudioHardwareServiceDeviceProperty_VirtualMainVolume
    addr.mScope=kAudioDevicePropertyScopeOutput
    var writable:DarwinBoolean=false
    guard AudioObjectIsPropertySettable(device,&addr,&writable)==noErr,writable.boolValue else {return nil}
    size=UInt32(MemoryLayout<Float32>.size)
    var value:Float32=0
    if let target {
        guard (0...100).contains(target) else {return nil}
        value=Float32(target)/100
#if !TEST
        guard AudioObjectSetPropertyData(device,&addr,0,nil,size,&value)==noErr else {return nil}
#endif
    }
    guard AudioObjectGetPropertyData(device,&addr,0,nil,&size,&value)==noErr,value.isFinite else {return nil}
    return Int((min(1,max(0,value))*100).rounded())
}

func input(_ command:String) {
    if command.hasPrefix("volume ") {
        guard let value = Int(command.dropFirst(7)),(0...100).contains(value) else {return}
        if outputLevel(set:value)==nil {failures += 1}
        lastMotion = "音量"
        return
    }
    if shortcut(command) {return}
#if TEST
    if command == "finishTest" {exit(mouseTypes == [.leftMouseDown,.leftMouseUp,.rightMouseDown,.rightMouseUp,.leftMouseDown,.leftMouseUp] && moveCount > 0 && scrollCount > 0 && tested == Set(shortcuts.keys) && missionCount == 1 && missionResult == "已收到，正在调用" ? 0 : 1)}
#endif
    let a = command.split(separator:" ")
    guard let op = a.first, var p = CGEvent(source:nil)?.location else {return}
    switch op {
    case "m","s":
        guard a.count == 3, let x = Double(a[1]), let y = Double(a[2]), abs(x)<3000, abs(y)<3000 else {return}
        if op == "m" { moveCount += 1; lastMotion = dragging ? "拖拽" : "移动" }
        else { scrollCount += 1; lastMotion = "滚动" }
#if !TEST
        if op == "s" {
            CGEvent(scrollWheelEvent2Source:nil,units:.pixel,wheelCount:2,wheel1:Int32(y),wheel2:Int32(x),wheel3:0)?.post(tap:.cghidEventTap)
        } else {
            p.x += x
            p.y += y
            let direct = !dragging && numbersActive() && AXIsProcessTrusted()
            if direct {
                if CGWarpMouseCursorPosition(p) == .success { directMoves += 1 }
                else { failures += 1 }
            }
            guard let event = CGEvent(mouseEventSource:nil,mouseType:dragging ? .leftMouseDragged : .mouseMoved,mouseCursorPosition:p,mouseButton:.left) else {return}
            event.setIntegerValueField(.mouseEventDeltaX,value:Int64(x.rounded()))
            event.setIntegerValueField(.mouseEventDeltaY,value:Int64(y.rounded()))
            event.post(tap:.cghidEventTap)
        }
#endif
    case "click": mouse(.leftMouseDown,p); mouse(.leftMouseUp,p)
    case "right": mouse(.rightMouseDown,p,.right); mouse(.rightMouseUp,p,.right)
    case "down": dragging = true; mouse(.leftMouseDown,p)
    case "up": if dragging { mouse(.leftMouseUp,p) }; dragging = false
    default: break
    }
}

var previous:[UInt64] = []
var codexStatus = "Codex 检测中"
var harnessStatus = "检测中"
func metrics() -> String {
    var cpu = host_cpu_load_info()
    var n = mach_msg_type_number_t(MemoryLayout.size(ofValue:cpu)/4)
    let result = withUnsafeMutablePointer(to:&cpu) { ptr in
        ptr.withMemoryRebound(to:integer_t.self,capacity:Int(n)) { host_statistics(mach_host_self(),HOST_CPU_LOAD_INFO,$0,&n) }
    }
    var values = [String:String]()
    if result == KERN_SUCCESS {
        let t = cpu.cpu_ticks
        let now = [t.0,t.1,t.2,t.3].map { UInt64($0) }
        if !previous.isEmpty {
            let d = zip(now,previous).map { ($0 &- $1) & 0xffffffff }
            values["CPU"] = "\(100 - d[2]*100/max(1,d.reduce(0,+)))%"
        }
        previous = now
    }
    var vm = vm_statistics64()
    n = mach_msg_type_number_t(MemoryLayout.size(ofValue:vm)/4)
    let ok = withUnsafeMutablePointer(to:&vm) { ptr in
        ptr.withMemoryRebound(to:integer_t.self,capacity:Int(n)) {host_statistics64(mach_host_self(),HOST_VM_INFO64,$0,&n)}
    }
    if ok == KERN_SUCCESS {
        let pages = UInt64(vm.active_count)+UInt64(vm.wire_count)+UInt64(vm.compressor_page_count)
        values["内存"] = String(format:"%.1f GB",Double(pages * UInt64(vm_kernel_page_size))/1073741824)
    }
    let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".repad-status.json")
    if let data = try? Data(contentsOf:file), data.count < 4096, let extra = try? JSONDecoder().decode([String:String].self,from:data) {
        for k in ["GPU","模型","Agent","构建"] { values[k] = extra[k] }
    }
    values["Codex"] = codexStatus.replacingOccurrences(of:"Codex ",with:"")
    values["volume"] = outputLevel().map(String.init) ?? "fixed"
    values["gestures"]="1.4"
    values["input"]=AXIsProcessTrusted() ? "ok" : "denied"
    values["DeepSeek"] = harnessStatus
    if values["Agent"] == nil { values["Agent"] = codexStatus }
    return String(decoding:try! JSONEncoder().encode(values),as:UTF8.self)
}

class Peer {
    let c:NWConnection
    let challenge = randomBytes()
    lazy var key = SymmetricKey(data:Data(HMAC<SHA256>.authenticationCode(for:challenge,using:SymmetricKey(data:secret))))
    var tx = 0, rx = 0
    var closed = false
    var last = Date()
    init(_ connection:NWConnection) {
        c = connection
        peers.insert(ObjectIdentifier(self))
        c.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled: self?.close()
            default: break
            }
        }
        c.start(queue:.main)
        send(challenge)
        receive()
        DispatchQueue.main.asyncAfter(deadline:.now()+6) { [weak self] in
            if let self, active !== self { self.close() }
        }
    }
    func close() {
        closed = true
        peers.remove(ObjectIdentifier(self))
        if active === self { input("up"); active = nil; status.stringValue = "等待扫码" }
        c.cancel()
    }
    func send(_ data:Data) {
        let meta = NWProtocolWebSocket.Metadata(opcode:.binary)
        c.send(content:data,contentContext:.init(identifier:"pad",metadata:[meta]),isComplete:true,completion:.contentProcessed { [weak self] error in if error != nil { self?.close() } })
    }
    func update() {
        if Date().timeIntervalSince(last)>6 { close(); return }
        tx += 1
        let msg = "S\(tx) \(metrics())"
        guard let data = try? AES.GCM.seal(Data(msg.utf8),using:key).combined else {close();return}
        send(data)
    }
    func receive() {
        c.receiveMessage { [self] data,_,_,error in
            rx += 1
            let prefix = "C\(rx) "
            guard !closed,error == nil,let data, data.count <= 512,
                  let box = try? AES.GCM.SealedBox(combined:data),
                  let plain = try? AES.GCM.open(box,using:key),
                  let msg = String(data:plain,encoding:.utf8),msg.hasPrefix(prefix) else {close();return}
            let cmd = String(msg.dropFirst(prefix.count))
            last = Date()
            if rx == 1 {
                guard cmd == "hello",active == nil else {close();return}
                moveCount = 0; scrollCount = 0; directMoves = 0; failures = 0
                lastMotion = "等待滑动"
                lastButton = "等待点击"; clickCount = 0
                active = self
                status.stringValue = AXIsProcessTrusted() ? "已连接" : "已配对 · 请授权辅助功能"
                update()
            } else if active === self { input(cmd) }
            receive()
        }
    }
}

#if !TEST
let app = NSApplication.shared
let compatibility = NSButton(checkboxWithTitle:"Numbers 指针兼容模式",target:nil,action:nil)
app.setActivationPolicy(.regular)
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:420,height:665),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
window.title = "RePad · 1.5.4"
window.center()
let stack = NSStackView()
stack.orientation = .vertical
stack.spacing = 14
stack.frame = window.contentView!.bounds
window.contentView!.addSubview(stack)
let title = NSTextField(labelWithString:"RePad")
title.font = .systemFont(ofSize:32,weight:.bold)
stack.addArrangedSubview(title)
stack.addArrangedSubview(NSTextField(labelWithString:"同一 Wi-Fi 下，用 RePad 扫码配对"))
let qr = NSImageView()
qr.widthAnchor.constraint(equalToConstant:260).isActive = true
qr.heightAnchor.constraint(equalToConstant:260).isActive = true
stack.addArrangedSubview(qr)
let menu = NSPopUpButton()
class Actions:NSObject,NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
    func applicationWillTerminate(_ notification:Notification) { active?.close() }
    var network = PairingNetwork()
    var previous: [String]?
    @objc func refresh() {
        network.manual = menu.titleOfSelectedItem
        updateAddresses(force: true)
    }
    func updateAddresses(force: Bool = false) {
        guard let ips = PairingNetwork.current() else { return }
        if !force && previous == ips { return }
        previous = ips
        let choice = network.selection(ips)
        menu.removeAllItems()
        menu.addItems(withTitles: ips)
        menu.isEnabled = !ips.isEmpty
        guard let ip = choice else {
            qr.image = nil
            if active == nil { status.stringValue = "等待局域网连接，恢复后自动刷新" }
            return
        }
        menu.selectItem(withTitle: ip)
        if active == nil { status.stringValue = "等待扫码" }
        let filter = CIFilter(name:"CIQRCodeGenerator")!
        filter.setValue(Data("repad1|\(ip)|\(secret.base64EncodedString())".utf8),forKey:"inputMessage")
        let ci = filter.outputImage!.transformed(by:.init(scaleX:5,y:5))
        let img = NSImage(size:NSSize(width:260,height:260))
        img.lockFocus()
        NSColor.white.setFill()
        NSRect(x:0,y:0,width:260,height:260).fill()
        let offset = floor((260-ci.extent.width)/2)
        NSGraphicsContext.current?.cgContext.draw(CIContext().createCGImage(ci,from:ci.extent)!,in:ci.extent.offsetBy(dx:offset,dy:offset))
        img.unlockFocus()
        qr.image = img
    }
    @objc func permission() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
    }
}
let actions = Actions()
app.delegate = actions
menu.target = actions
menu.action = #selector(Actions.refresh)
stack.addArrangedSubview(menu)
stack.addArrangedSubview(status)
compatibility.state = .on
stack.addArrangedSubview(compatibility)
let diagnostics = NSTextField(labelWithString:"")
diagnostics.font = .monospacedDigitSystemFont(ofSize:12,weight:.regular)
stack.addArrangedSubview(diagnostics)
let missionLabel = NSTextField(labelWithString:"等待四指上滑")
stack.addArrangedSubview(missionLabel)
let codexLabel = NSTextField(labelWithString:codexStatus)
stack.addArrangedSubview(codexLabel)
let monitor = CodexMonitor()
let harness = HarnessMonitor()
let monitorQueue = DispatchQueue(label:"local.repad.codex",qos:.utility)
var scanning = false
func refreshCodex() {
    guard !scanning else { return }
    scanning = true
    monitorQueue.async {
        let result = monitor.read()
        let deep = harness.read()
        DispatchQueue.main.async {
            codexStatus = result
            harnessStatus = deep
            codexLabel.stringValue = result + "    ·    DeepSeek " + deep
            scanning = false
        }
    }
}
refreshCodex()
let button = NSButton(title:"授权辅助功能以控制鼠标",target:actions,action:#selector(Actions.permission))
stack.addArrangedSubview(button)
stack.addArrangedSubview(NSTextField(labelWithString:"二维码含控制密钥，请勿分享。关闭窗口即断开。"))
actions.updateAddresses()
#endif
let params = NWParameters.tcp
#if TEST
params.requiredInterfaceType = .loopback
#endif
let ws = NWProtocolWebSocket.Options()
ws.autoReplyPing = true
ws.maximumMessageSize = 1024
params.defaultProtocolStack.applicationProtocols.insert(ws,at:0)
let listener = try NWListener(using:params,on:48732)
listener.stateUpdateHandler = { if case .failed(let e) = $0 {status.stringValue = e.localizedDescription} }
listener.newConnectionHandler = { if peers.count < 8 { _ = Peer($0) } else {$0.cancel()} }
#if TEST
listener.stateUpdateHandler = { state in
    if case .failed(let error) = state {fatalError(error.localizedDescription)}
    if case .ready = state {
        print("repad1|127.0.0.1|" + secret.base64EncodedString())
        fflush(stdout)
    }
}
listener.start(queue:.main)
DispatchQueue.main.asyncAfter(deadline:.now()+20) { exit(1) }
dispatchMain()
#else
listener.start(queue:.main)
_ = Timer.scheduledTimer(withTimeInterval:1,repeats:true) { _ in
    actions.updateAddresses()
    refreshCodex()
    button.isHidden = AXIsProcessTrusted()
    if active != nil { status.stringValue = button.isHidden ? "已连接" : "已配对 · 请授权辅助功能" }
    missionLabel.isHidden = active == nil
    let feedback = Date().timeIntervalSince(lastButtonTime) < 1.6 ? lastButton : "点击"
    missionLabel.stringValue = "\(feedback) (\(clickCount)) · 调度中心 · 收到 \(missionCount) 次 · \(missionResult)"
    diagnostics.isHidden = active == nil
    diagnostics.stringValue = AXIsProcessTrusted() ?
        "\(lastMotion)  ·  移动 \(moveCount)  滚动 \(scrollCount)  兼容 \(directMoves)  错误 \(failures)" :
        "未授权辅助功能 · 已收到 \(moveCount) 条移动指令"
    qr.isHidden = active != nil
    active?.update()
}
window.makeKeyAndOrderFront(nil)
app.activate(ignoringOtherApps:true)
app.run()

#endif
