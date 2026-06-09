import AVFoundation
import Combine
import Foundation
import Speech

enum SpeechDictationState: Equatable {
    case idle
    case preparing
    case listening
    case denied(String)
}

@MainActor
final class SpeechDictationService: ObservableObject {
    @Published private(set) var state: SpeechDictationState = .idle
    @Published private(set) var livePreview: String = ""

    private let audioEngine = AVAudioEngine()
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var baseText = ""

    var isListening: Bool {
        if case .listening = state { return true }
        return false
    }

    init() {
        speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "sv_SE"))
            ?? SFSpeechRecognizer(locale: Locale(identifier: "en_US"))
    }

    func toggle(notesStore: NotesStore) async {
        if isListening {
            stop()
        } else {
            await start(notesStore: notesStore)
        }
    }

    func start(notesStore: NotesStore) async {
        guard let speechRecognizer, speechRecognizer.isAvailable else {
            state = .denied("Taligenkänning är inte tillgänglig på den här datorn.")
            return
        }

        state = .preparing
        livePreview = ""

        let speechStatus = await requestSpeechAuthorization()
        guard speechStatus == .authorized else {
            state = .denied("Tillåt taligenkänning under Integritet i Systeminställningar.")
            return
        }

        let micGranted = await requestMicrophoneAccess()
        guard micGranted else {
            state = .denied("Tillåt mikrofon under Integritet i Systeminställningar.")
            return
        }

        stopEngine()

        baseText = notesStore.text
        if !baseText.isEmpty, !baseText.hasSuffix(" "), !baseText.hasSuffix("\n") {
            baseText += " "
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if speechRecognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        recognitionTask = speechRecognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    let transcript = result.bestTranscription.formattedString
                    self.livePreview = transcript
                    notesStore.text = self.baseText + transcript
                    if result.isFinal {
                        self.finishListening()
                    }
                } else if error != nil {
                    self.finishListening()
                }
            }
        }

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak request] buffer, _ in
            request?.append(buffer)
        }

        do {
            audioEngine.prepare()
            try audioEngine.start()
            state = .listening
        } catch {
            stopEngine()
            state = .denied("Kunde inte starta mikrofonen.")
        }
    }

    func stop() {
        finishListening()
    }

    private func finishListening() {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        stopEngine()
        livePreview = ""
        if case .denied = state {
            return
        }
        state = .idle
    }

    private func stopEngine() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
    }

    private func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    private func requestMicrophoneAccess() async -> Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        switch status {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        default:
            return false
        }
    }
}
