import CoreHaptics
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let haptics = BreathHaptics()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NafasNative") else { return }
    let channel = FlutterMethodChannel(name: "nafas/native", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "supportsHaptics":
        result(self.haptics.isSupported)
      case "breath":
        self.haptics.play(phase: args?["phase"] as? String ?? "", seconds: args?["seconds"] as? Double ?? 0)
        result(nil)
      case "stop":
        self.haptics.stop()
        result(nil)
      case "keepAwake":
        UIApplication.shared.isIdleTimerDisabled = args?["on"] as? Bool ?? false
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

/// Gentle haptic guidance: a soft swell while breathing in, a fade while
/// breathing out, and a single light tap when a hold begins.
final class BreathHaptics {
  let isSupported = CHHapticEngine.capabilitiesForHardware().supportsHaptics
  private var engine: CHHapticEngine?
  private var player: CHHapticPatternPlayer?

  func play(phase: String, seconds: Double) {
    guard isSupported, seconds > 0 else { return }
    stop()
    do {
      if engine == nil {
        let newEngine = try CHHapticEngine()
        newEngine.isAutoShutdownEnabled = true
        newEngine.resetHandler = { [weak self] in self?.engine = nil }
        engine = newEngine
      }
      try engine?.start()
      player = try engine?.makePlayer(with: pattern(phase: phase, seconds: min(seconds, 29)))
      try player?.start(atTime: CHHapticTimeImmediate)
    } catch {
      engine = nil
    }
  }

  func stop() {
    try? player?.stop(atTime: CHHapticTimeImmediate)
    player = nil
  }

  private func pattern(phase: String, seconds: Double) throws -> CHHapticPattern {
    let tap = CHHapticEvent(
      eventType: .hapticTransient,
      parameters: [
        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.5),
        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2),
      ],
      relativeTime: 0)
    guard phase == "inhale" || phase == "exhale" else {
      return try CHHapticPattern(events: [tap], parameters: [])
    }
    let swell = CHHapticEvent(
      eventType: .hapticContinuous,
      parameters: [
        CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.05),
      ],
      relativeTime: 0,
      duration: seconds)
    let rising = phase == "inhale"
    let curve = CHHapticParameterCurve(
      parameterID: .hapticIntensityControl,
      controlPoints: [
        CHHapticParameterCurve.ControlPoint(relativeTime: 0, value: rising ? 0.06 : 0.42),
        CHHapticParameterCurve.ControlPoint(relativeTime: seconds, value: rising ? 0.42 : 0.03),
      ],
      relativeTime: 0)
    return try CHHapticPattern(events: [tap, swell], parameterCurves: [curve])
  }
}
