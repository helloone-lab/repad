import Flutter
import UIKit
import Network

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RePadNetwork")!
    let channel = FlutterMethodChannel(name: "repad/network", binaryMessenger: registrar.messenger())
    let transport = PadTransport()
    channel.setMethodCallHandler { call, reply in transport.handle(call, reply) }
  }
}

private final class PadTransport {
  var current: NWConnection?
  var session = -1
  func handle(_ call: FlutterMethodCall, _ reply: @escaping FlutterResult) {
    guard let args = call.arguments as? [String:Any], let id = args["id"] as? Int else {
      reply(FlutterMethodNotImplemented); return
    }
    if call.method == "open", let host = args["host"] as? String, IPv4Address(host) != nil,
       let endpoint = URL(string: "ws://\(host):48732/") {
      current?.cancel()
      let params = NWParameters.tcp
      params.defaultProtocolStack.applicationProtocols.insert(NWProtocolWebSocket.Options(), at: 0)
      // WebSocket handshakes need a URL endpoint including the request path.
      let c = NWConnection(to: .url(endpoint), using: params)
      current = c
      session = id
      var pending: FlutterResult? = reply
      c.stateUpdateHandler = { [weak c] state in
        guard let finish = pending else { return }
        switch state {
        case .ready: pending = nil; finish(nil)
        case .waiting(let err), .failed(let err):
          pending = nil
          let denied = c?.currentPath?.unsatisfiedReason == .localNetworkDenied
          finish(FlutterError(code: "network", message: denied ? "iOS 拒绝本地网络访问" : "连接失败 · \(err)", details: nil))
          c?.cancel()
        case .cancelled: pending = nil; finish(FlutterError(code: "cancel", message: "连接取消", details: nil))
        default: break
        }
      }
      c.start(queue: .main)
      return
    }
    guard session == id, let c = current else { reply(nil); return }
    switch call.method {
    case "read":
      c.receiveMessage { data, _, _, error in
        if let data, error == nil { reply(FlutterStandardTypedData(bytes: data)) }
        else { reply(FlutterError(code: "read", message: "Mac 已断开连接", details: nil)) }
      }
    case "send":
      guard let bytes = args["bytes"] as? FlutterStandardTypedData else {reply(FlutterMethodNotImplemented);return}
      let context = NWConnection.ContentContext(identifier: "pad", metadata: [NWProtocolWebSocket.Metadata(opcode: .binary)])
      c.send(content: bytes.data, contentContext: context, isComplete: true, completion: .contentProcessed { error in
        if error != nil { c.cancel() }
      })
      reply(nil)
    case "close": current = nil; c.cancel(); reply(nil)
    default: reply(FlutterMethodNotImplemented)
    }
  }
}
