import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(Settings.self) private var settings
    @State private var twoColumns = false

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                ServerSection(serverURL: $settings.serverURL, token: $settings.token)
                Section {
                    NavigationLink("Daily targets") { TargetsView() }
                }
                ConnectorSection(serverURL: settings.serverURL)
            }
            .scrollContentBackground(.hidden)
            .sideColumn(twoColumns)
            .background(GlowBackground())
            .tracksTwoColumns($twoColumns)
            .navigationTitle("Settings")
        }
    }
}

/// First run: nothing works until the app knows where the server is.
struct SetupView: View {
    @Environment(Settings.self) private var settings
    @State private var twoColumns = false

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Text("This app shows the macros you log by talking to Claude. Point it at your macro-tracker server to get started.")
                    .foregroundStyle(.secondary)
            }
            ServerSection(serverURL: $settings.serverURL, token: $settings.token)
        }
        .scrollContentBackground(.hidden)
        .sideColumn(twoColumns)
        .background(GlowBackground())
        .tracksTwoColumns($twoColumns)
        .navigationTitle("Connect Server")
    }
}

struct ServerSection: View {
    @Binding var serverURL: String
    @Binding var token: String

    var body: some View {
        Section {
            TextField("https://macro-tracker.you.workers.dev", text: $serverURL)
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField("Auth token", text: $token)
                .textContentType(.password)
        } header: {
            Text("Server")
        } footer: {
            Text("The Worker URL from `npm run deploy` and the AUTH_TOKEN secret you set.")
        }
    }
}

/// The URL to paste into claude.ai as a custom connector. The token goes in a request header there, never in the URL.
struct ConnectorSection: View {
    var serverURL: String
    @State private var copied = false

    private var connectorURL: String? {
        guard let url = URL(string: serverURL), url.host != nil else { return nil }
        return url.appendingPathComponent("mcp").absoluteString
    }

    var body: some View {
        Section {
            if let connectorURL {
                Button {
                    UIPasteboard.general.string = connectorURL
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy connector URL", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
            } else {
                Text("Enter the server URL first.").foregroundStyle(.secondary)
            }
        } header: {
            Text("Claude connector")
        } footer: {
            Text("In claude.ai, open Settings › Connectors › Add custom connector and paste this URL. Add a request header named `authorization` with the value `Bearer`, a space, then your auth token. Claude keeps the token in that header, not in the URL.")
        }
    }
}

/// Daily goals. Calories aren't typed: they're worked out from protein, carbs and fat (4, 4 and 9 kcal a gram).
struct TargetsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var protein: Double?
    @State private var carbs: Double?
    @State private var fat: Double?
    @State private var error: String?
    @State private var saving = false
    @State private var twoColumns = false

    var body: some View {
        GlassForm {
            Group {
                FormHint("Tap protein, carbs or fat to change them. Calories follow.")
                MacroInputs(protein: $protein, carbs: $carbs, fat: $fat)
                if let error { FormError(message: error) }
            }
            .sideColumn(twoColumns)
        }
        .tracksTwoColumns($twoColumns)
        .navigationTitle("Daily Targets")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(saving || protein == nil || carbs == nil || fat == nil)
            }
        }
        .onAppear {
            // It can appear again while a target is half typed, which must not be written over.
            guard protein == nil, carbs == nil, fat == nil, let t = model.day?.targets else { return }
            protein = t.protein_g; carbs = t.carbs_g; fat = t.fat_g
        }
    }

    private func save() async {
        guard let protein, let carbs, let fat else { return }
        saving = true
        defer { saving = false }
        let kcal = Macros.kcal(protein: protein, carbs: carbs, fat: fat)
        error = await model.perform { api in
            _ = try await api.setTargets(Macros(kcal: kcal, protein_g: protein, carbs_g: carbs, fat_g: fat))
        }
        if error == nil { dismiss() }
    }
}
