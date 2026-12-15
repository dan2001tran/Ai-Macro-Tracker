import Foundation
import Observation

/// Server address (UserDefaults) and token (Keychain). Everything else lives on the server.
@Observable @MainActor
final class Settings {
    var serverURL: String {
        didSet { UserDefaults.standard.set(serverURL, forKey: "serverURL") }
    }
    var token: String {
        didSet { Keychain.set("token", token) }
    }

    init() {
        serverURL = UserDefaults.standard.string(forKey: "serverURL") ?? ""
        // MACRO_TOKEN is only set by the UI test runner, so CI screenshots can skip Keychain.
        token = ProcessInfo.processInfo.environment["MACRO_TOKEN"] ?? Keychain.get("token") ?? ""
    }

    var isConfigured: Bool { API.fromSettings(self) != nil }
}
