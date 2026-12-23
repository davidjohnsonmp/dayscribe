import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: DayScribeModel
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey = KeychainStore.load() ?? ""
    @State private var modelName = ""
    @State private var savedMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Settings").font(.title2.bold())
            GroupBox("Cloud summarisation") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("OpenAI API key")
                    SecureField("sk-…", text: $apiKey).textFieldStyle(.roundedBorder)
                    Text("The key is stored in macOS Keychain. DayScribe sends transcript text to the OpenAI Responses API for summarisation; it does not upload the audio recording.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Model")
                    TextField("gpt-6.3-astra", text: $modelName).textFieldStyle(.roundedBorder)
                    Text("The model name can be changed to any model enabled for your API account.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            GroupBox("Local transcription") {
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent("Engine", value: "WhisperKit / Core ML")
                    LabeledContent("Model", value: TranscriptionService.modelName)
                    LabeledContent("Languages", value: "Automatic multilingual detection")
                    LabeledContent("Processing", value: "On this Mac")
                }
                .padding(.vertical, 4)
            }
            if let savedMessage {
                Text(savedMessage).font(.caption).foregroundStyle(.green)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save settings") {
                    do {
                        try model.saveAPIKey(apiKey)
                        model.summaryModel = modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "gpt-6.3-astra" : modelName
                        savedMessage = "Settings saved."
                    } catch {
                        savedMessage = error.localizedDescription
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 500)
        .onAppear { modelName = model.summaryModel }
    }
}
