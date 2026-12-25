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

    var body: some View {
        NavigationStack {
            Form {
                Section("Messy dictation") {
                    TextField("Type or dictate something", text: $raw, axis: .vertical)
                        .lineLimit(3...10)
                }
                Section {
                    Button(working ? "Cleaning…" : "Clean it up") { run() }
                        .disabled(working || raw.isEmpty)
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
