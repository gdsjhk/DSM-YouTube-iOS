import SwiftUI
import AVFoundation

@main
struct DSMYouTubeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    init() {
        AudioSessionManager.shared.configureForPlayback()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        AudioSessionManager.shared.configureForPlayback()
        return true
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        if UserDefaults.standard.object(forKey: "bg_play_enabled") as? Bool ?? true {
            AudioSessionManager.shared.configureForPlayback()
        }
    }
}

final class AudioSessionManager {
    static let shared = AudioSessionManager()
    private init() {}

    func configureForPlayback() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback, options: [.allowAirPlay, .allowBluetooth])
            try session.setActive(true)
        } catch {
            // Non-fatal; playback will still work in foreground
        }
    }
}
