@preconcurrency import SwiftGodotRuntime
import FirebaseCore
import FirebaseAppCheck

@Godot
class FirebaseCorePlugin: RefCounted, @unchecked Sendable {
    @Signal var firebase_initialized: SimpleSignal
    @Signal("message") var firebase_error: SignalWithArguments<String>

    private var isInitialized = false

    @Callable
    func initialize() {
        guard !isInitialized else { return }
        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let options = FirebaseOptions(contentsOfFile: path) else {
            firebase_error.emit("GoogleService-Info.plist not found in app bundle. Add it to the Xcode project target.")
            return
        }
        // App Check must be configured BEFORE FirebaseApp.configure(): the
        // factory is read once, when the default app is created, and Auth /
        // Firestore attach tokens through the interop layer from then on.
        FirebaseAppCheckPlugin.installProviderFactory()
        FirebaseApp.configure(options: options)
        isInitialized = true
        firebase_initialized.emit()
    }

    @Callable
    func is_initialized() -> Bool {
        return isInitialized
    }
}
