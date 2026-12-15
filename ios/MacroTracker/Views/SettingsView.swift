import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(Settings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                ServerSection(serverURL: $settings.serverURL, token: $settings.token)
                Section {
                    NavigationLink("Daily targets") { TargetsView() }
                }
                ConnectorSection(serverURL: settings.serverURL, token: settings.token)
            }
            .scrollContentBackground(.hidden)
            .background(GlowBackground())
            .navigationTitle("Settings")
        }
    }
}

/// First run: nothing works until the app knows where the server is.
struct SetupView: View {
    @Environment(Settings.self) private var settings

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
        .background(GlowBackground())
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

/// The URL to paste into claude.ai as a custom connector. Lives here so the phone, which holds the token, can hand it over.
struct ConnectorSection: View {
    var serverURL: String
    var token: String
    @State private var copied = false

    private var connectorURL: String? {
        guard let url = URL(string: serverURL), url.host != nil, !token.isEmpty else { return nil }
        return url.appendingPathComponent("mcp").appendingPathComponent(token).absoluteString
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
                Text("Enter the server and token first.").foregroundStyle(.secondary)
            }
        } header: {
            Text("Claude connector")
        } footer: {
            Text("In claude.ai, open Settings › Connectors › Add custom connector and paste this URL. The token is inside it, so share it with no one.")
        }
    }
}

struct TargetsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var kcal: Double?
    @State private var protein: Double?
    @State private var carbs: Double?
    @State private var fat: Double?
    @State private var error: String?
    @State private var saving = false

    var body: some View {
        Form {
            Section {
                field("Calories", $kcal, unit: "kcal")
                field("Protein", $protein, unit: "g")
                field("Carbs", $carbs, unit: "g")
                field("Fat", $fat, unit: "g")
            } footer: {
                if let kcal, let protein, let carbs, let fat, kcal > 0 {
                    let fromMacros = protein * 4 + carbs * 4 + fat * 9
                    Text("Macros add up to \(fromMacros.kcalText) kcal.")
                }
            }
            if let error {
                Section { Text(error).foregroundStyle(.red) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(GlowBackground())
        .navigationTitle("Daily Targets")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(saving || kcal == nil || protein == nil || carbs == nil || fat == nil)
            }
        }
        .onAppear {
            guard let t = model.day?.targets else { return }
            kcal = t.kcal; protein = t.protein_g; carbs = t.carbs_g; fat = t.fat_g
        }
    }

    private func field(_ label: String, _ value: Binding<Double?>, unit: String) -> some View {
        LabeledContent(label) {
            HStack(spacing: 4) {
                TextField("0", value: value, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }

    private func save() async {
        guard let kcal, let protein, let carbs, let fat else { return }
        saving = true
        defer { saving = false }
        error = await model.perform { api in
            _ = try await api.setTargets(Macros(kcal: kcal, protein_g: protein, carbs_g: carbs, fat_g: fat))
        }
        if error == nil { dismiss() }
    }
}
