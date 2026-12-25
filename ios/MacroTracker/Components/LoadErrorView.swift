import SwiftUI

/// What a screen shows when its data didn't load: the reason and a retry.
struct LoadErrorView: View {
    var title: String
    var message: String
    var retry: @MainActor () async -> Void

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: "wifi.exclamationmark")
        } description: {
            Text(message)
        } actions: {
            FormButton("Try Again") { Task { await retry() } }
        }
    }
}
