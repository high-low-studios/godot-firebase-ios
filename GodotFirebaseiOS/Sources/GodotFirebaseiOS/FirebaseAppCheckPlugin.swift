@preconcurrency import SwiftGodotRuntime
import FirebaseCore
import FirebaseAppCheck

/// App Attest provider factory. Firebase ships factories for DeviceCheck and
/// the debug provider but not for App Attest, which every app has to write.
final class AppAttestProviderFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
        return AppAttestProvider(app: app)
    }
}

/// Firebase App Check.
///
/// The provider is chosen by the `FirebaseAppCheckProvider` Info.plist key,
/// read once by FirebaseCorePlugin.initialize() before FirebaseApp.configure().
/// A plist key rather than a callable because the autoload initializes Firebase
/// in its own _ready(), before any game code can run.
///
///   app_attest    App Attest (iOS 14+). Needs the App Attest capability and
///                 the `com.apple.developer.devicecheck.appattest-environment`
///                 entitlement set to `production`: App Check does not accept
///                 tokens from the App Attest sandbox environment.
///   device_check  DeviceCheck.
///   debug         The debug provider. Prints a debug token to the device log
///                 on first launch; register it in the Firebase console. For
///                 builds that cannot attest (Simulator, a bundle id that does
///                 not match the registered app). Never ship it.
///   (absent)      No factory is installed, and the SDK's default applies
///                 (DeviceCheck).
///
/// Once a provider is installed, Auth and Firestore attach App Check tokens to
/// their requests on their own. get_app_check_token() is for everything else,
/// such as a Cloud Function called over plain HTTPS, which must send the token
/// in an `X-Firebase-AppCheck` header.
@Godot
class FirebaseAppCheckPlugin: RefCounted, @unchecked Sendable {
    @Signal("token") var app_check_token_result: SignalWithArguments<String>
    @Signal("error_message") var app_check_token_error: SignalWithArguments<String>

    static let infoPlistKey = "FirebaseAppCheckProvider"
    static var installedProvider = "none"

    static func installProviderFactory() {
        let requested = (Bundle.main.object(forInfoDictionaryKey: infoPlistKey) as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        switch requested {
        case "app_attest":
            if #available(iOS 14.0, *) {
                AppCheck.setAppCheckProviderFactory(AppAttestProviderFactory())
                installedProvider = "app_attest"
            } else {
                AppCheck.setAppCheckProviderFactory(DeviceCheckProviderFactory())
                installedProvider = "device_check"
            }
        case "device_check":
            AppCheck.setAppCheckProviderFactory(DeviceCheckProviderFactory())
            installedProvider = "device_check"
        case "debug":
            AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
            installedProvider = "debug"
        case "":
            installedProvider = "none"
        default:
            print("GodotFirebaseiOS: unknown \(infoPlistKey) '\(requested)'; no App Check provider installed.")
            installedProvider = "none"
        }
        print("GodotFirebaseiOS: App Check provider = \(installedProvider)")
    }

    /// The provider installed at initialize(): "app_attest", "device_check",
    /// "debug" or "none" (none = the SDK default applies).
    @Callable
    func get_provider() -> String {
        return FirebaseAppCheckPlugin.installedProvider
    }

    @Callable
    func get_app_check_token(forceRefresh: Bool) {
        guard FirebaseApp.app() != nil else {
            app_check_token_error.emit("Firebase not initialized")
            return
        }
        AppCheck.appCheck().token(forcingRefresh: forceRefresh) { [weak self] token, error in
            guard let self else { return }
            Task { @MainActor in
                if let error {
                    let nsError = error as NSError
                    self.app_check_token_error.emit("[\(nsError.code)] \(error.localizedDescription)")
                    return
                }
                self.app_check_token_result.emit(token?.token ?? "")
            }
        }
    }
}
