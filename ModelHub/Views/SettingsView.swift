import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: ModelStore

    var body: some View {
        Form {
            Section {
                SecureField("sk-or-…", text: $store.openRouterKey)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Link("Get an OpenRouter key", destination: Provider.openRouter.keysURL)
            } header: { Text("OpenRouter") } footer: {
                Text("Optional for browsing models. Required for the Workspace.")
            }

            Section {
                SecureField("gsk_…", text: $store.groqKey)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Link("Get a Groq key", destination: Provider.groq.keysURL)
            } header: { Text("Groq") } footer: {
                Text("Required to list Groq models and to use them.")
            }

            Section {
                SecureField("Z.ai standard API key", text: $store.zaiKey)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Link("Get a Z.ai key", destination: Provider.zai.keysURL)
                Link("Check model pricing", destination: URL(string: "https://docs.z.ai/guides/overview/pricing")!)
            } header: { Text("Z.ai · GLM") } footer: {
                Text("Required to send GLM requests. Free models are listed from published pricing; availability and limits may change. Use a standard API key, not a Coding Plan key.")
            }

            Section {
                Button("Save & Reload Models") { Task { await store.refresh() } }
            } footer: {
                Text("Keys are stored in the iOS Keychain on this device only.")
            }

            Section("Display") {
                Toggle("Show free models only", isOn: $store.freeOnly)
            }

            Section("About") {
                LabeledContent("Version", value: "1.0")
                Text("Ranking scores are a heuristic (size, context, recency, capabilities), not an official benchmark.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
    }
}
