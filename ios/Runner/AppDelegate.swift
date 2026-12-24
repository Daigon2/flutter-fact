import Flutter
import UIKit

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
    // P64: die IANA-Zone des Geräts für den Daily-Tag des Servers
    // (lib/services/time_zone/platform_time_zone.dart).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FactTimeZone") {
      let channel = FlutterMethodChannel(
        name: "fact/time_zone", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        if call.method == "current" {
          result(TimeZone.current.identifier)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
    // P127: der Ordner mit eigenen Fotos gehört nicht in die iCloud-Sicherung
    // (lib/services/photos/device_photo_files.dart).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FactPhotoBackup") {
      let channel = FlutterMethodChannel(
        name: "fact/photo_backup", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        guard call.method == "exclude", let path = call.arguments as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        var folder = URL(fileURLWithPath: path, isDirectory: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        do {
          try folder.setResourceValues(values)
          result(nil)
        } catch {
          result(FlutterError(code: "exclude_failed", message: nil, details: nil))
        }
      }
    }
  }
}
