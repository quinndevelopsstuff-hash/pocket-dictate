import SwiftUI

@main
struct PocketDictateApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @State private var raw = "um so tell him ill be there at like five no wait six and uh bring the the charger"
    @State private var cleaned = ""
    @State private var message: String?
    @State private var working = false
    @State private var recorder = Recorder()

    var body: some View {
        NavigationStack {
            Form {
                Section("Messy dictation") {
                    TextField("Type or dictate something", text: $raw, axis: .vertical)
                        .lineLimit(3...10)
                }
                Section {
                    Button(recorder.isRecording ? "Stop and clean up" : "Record",
                           systemImage: recorder.isRecording ? "stop.circle.fill" : "mic.circle.fill") {
                        toggleRecording()
                    }
                    .font(.title2)
                    .tint(recorder.isRecording ? .red : .accentColor)
                    .disabled(working)
                }
                Section {
                    Button(working ? "Cleaning…" : "Clean it up") { run() }
                        .disabled(working || raw.isEmpty || recorder.isRecording)
                }
                if !cleaned.isEmpty {
                    Section("Cleaned") {
                        Text(cleaned).textSelection(.enabled)
                        Button("Copy") { UIPasteboard.general.string = cleaned }
                    }
                }
                if let message {
                    Section { Text(message).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Dictate")
            .onChange(of: recorder.transcript) { _, text in
                if !text.isEmpty { raw = text }
            }
        }
    }

    private func toggleRecording() {
        message = nil
        if recorder.isRecording {
            working = true
            Task {
                let text = await recorder.stop()
                working = false
                if text.isEmpty {
                    message = recorder.problem ?? "I didn't hear anything."
                } else {
                    raw = text
                    run()
                }
            }
        } else {
            cleaned = ""
            Task {
                do { try await recorder.start() }
                catch { message = error.localizedDescription }
            }
        }
    }

    private func run() {
        message = Cleaner.problem
        guard message == nil else { return }
        working = true
        Task {
            do { cleaned = try await Cleaner.clean(raw) }
            catch { message = error.localizedDescription }
            working = false
        }
    }
}
