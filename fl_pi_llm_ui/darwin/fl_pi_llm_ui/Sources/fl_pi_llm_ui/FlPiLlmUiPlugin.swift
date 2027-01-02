#if os(iOS)
import Flutter
#elseif os(macOS)
import FlutterMacOS
#endif
import Foundation

@objc(FlPiLlmUiPlugin)
public final class FlPiLlmUiPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
    private static let methodChannelName = "fl_pi_llm_ui/apple_speech"
    private static let eventChannelName = "fl_pi_llm_ui/apple_speech/events"

    private let bridge = AppleSpeechBridge()

    public static func register(with registrar: FlutterPluginRegistrar) {
        #if os(iOS)
        let messenger = registrar.messenger()
        #elseif os(macOS)
        let messenger = registrar.messenger
        #endif

        let instance = FlPiLlmUiPlugin()
        let method = FlutterMethodChannel(name: methodChannelName, binaryMessenger: messenger)
        let events = FlutterEventChannel(name: eventChannelName, binaryMessenger: messenger)
        registrar.addMethodCallDelegate(instance, channel: method)
        events.setStreamHandler(instance)
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        bridge.setEventSink(nil)
        bridge.cancelInstall()
        bridge.cancel(sessionId: nil) {}
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        bridge.setEventSink(events)
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        bridge.setEventSink(nil)
        return nil
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "isAvailable":
            let localeId = args["locale"] as? String ?? ""
            bridge.isAvailable(localeId: localeId) { available in
                DispatchQueue.main.async { result(available) }
            }
        case "isInstalled":
            let localeId = args["locale"] as? String ?? ""
            bridge.isInstalled(localeId: localeId) { installed in
                DispatchQueue.main.async { result(installed) }
            }
        case "installAsset":
            let localeId = args["locale"] as? String ?? ""
            bridge.installAsset(localeId: localeId) { err in
                DispatchQueue.main.async {
                    if let err {
                        result(err)
                    } else {
                        result(nil)
                    }
                }
            }
        case "cancelInstall":
            bridge.cancelInstall()
            result(nil)
        case "start":
            let localeId = args["locale"] as? String ?? ""
            let hotwords = args["hotwords"] as? [String] ?? []
            let sessionId = (args["sessionId"] as? NSNumber)?.intValue ?? 0
            bridge.start(sessionId: sessionId, localeId: localeId, hotwords: hotwords) { err in
                DispatchQueue.main.async {
                    if let err {
                        result(err)
                    } else {
                        result(nil)
                    }
                }
            }
        case "finish":
            let sessionId = (args["sessionId"] as? NSNumber)?.intValue
            bridge.finish(sessionId: sessionId) {
                DispatchQueue.main.async { result(nil) }
            }
        case "cancel":
            let sessionId = (args["sessionId"] as? NSNumber)?.intValue
            bridge.cancel(sessionId: sessionId) {
                DispatchQueue.main.async { result(nil) }
            }
        case "unloadIdle":
            bridge.unloadIdle {
                DispatchQueue.main.async { result(nil) }
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }
}
