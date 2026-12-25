import AVFoundation
import Observation
import Speech

/// Records the mic and transcribes it live, on this device only.
@MainActor
@Observable
final class Recorder {
    enum Problem: LocalizedError {
        case permission, unavailable, noMic
        var errorDescription: String? {
            switch self {
            case .permission: "Allow Microphone and Speech Recognition for Dictate in Settings."
            case .unavailable: "On-device speech recognition isn't available right now."
            case .noMic: "Couldn't get audio from the microphone."
            }
        }
    }

    private(set) var isRecording = false
    private(set) var transcript = ""
    private(set) var problem: String?

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var starting = false
    @ObservationIgnored private var finished = false

    func start() async throws {
        guard !isRecording, !starting else { return }
        starting = true
        defer { starting = false }

        guard await Self.speechAllowed(), await AVAudioApplication.requestRecordPermission() else {
            throw Problem.permission
        }
        guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable,
              recognizer.supportsOnDeviceRecognition else { throw Problem.unavailable }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw Problem.noMic }
        Self.installTap(on: input, format: format, request: request)
        engine.prepare()
        do { try engine.start() } catch {
            input.removeTap(onBus: 0)
            throw error
        }

        transcript = ""
        problem = nil
        finished = false
        self.request = request
        task = Self.recognize(recognizer, request) { [weak self] text, done, error in
            Task { @MainActor in self?.receive(text, done: done, error: error) }
        }
        isRecording = true
    }

    /// Stops the mic, then waits up to 3 seconds for the last words.
    func stop() async -> String {
        guard isRecording else { return transcript }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        isRecording = false
        for _ in 0..<30 where !finished {
            try? await Task.sleep(for: .milliseconds(100))
        }
        task?.cancel()
        task = nil
        request = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return transcript
    }

    private func receive(_ text: String?, done: Bool, error: String?) {
        guard !finished else { return }
        if let text, !text.isEmpty { transcript = text }
        if let error { problem = error }
        if done || error != nil { finished = true }
    }

    // These callbacks run off the main thread, so they're built outside the main actor.
    private nonisolated static func speechAllowed() async -> Bool {
        await withCheckedContinuation { done in
            SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0 == .authorized) }
        }
    }

    private nonisolated static func installTap(
        on node: AVAudioInputNode, format: AVAudioFormat, request: SFSpeechAudioBufferRecognitionRequest
    ) {
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
    }

    private nonisolated static func recognize(
        _ recognizer: SFSpeechRecognizer, _ request: SFSpeechAudioBufferRecognitionRequest,
        update: @escaping @Sendable (String?, Bool, String?) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            update(result?.bestTranscription.formattedString, result?.isFinal ?? false,
                   error?.localizedDescription)
        }
    }
}
