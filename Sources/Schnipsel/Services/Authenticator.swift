import LocalAuthentication

/// Touch ID oder, falls nicht vorhanden, das Anmeldepasswort.
@MainActor
enum Authenticator {
    static func authenticate(reason: String, _ completion: @escaping @MainActor (Bool) -> Void) {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return completion(false) }
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { @Sendable success, _ in
            Task { @MainActor in completion(success) }
        }
    }
}
