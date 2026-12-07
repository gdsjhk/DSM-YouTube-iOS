import Foundation
import Speech
import AVFoundation

final class VoiceSearchManager: ObservableObject {
    @Published var isListening = false
    @Published var recognizedText = ""
    @Published var errorMessage: String?

    private var audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var speechRecognizer: SFSpeechRecognizer?

    init() {
        // Prefer Khmer if supported on device, otherwise fall back to current/English locale
        if let khmer = SFSpeechRecognizer(locale: Locale(identifier: "km-KH")), khmer.isAvailable {
            speechRecognizer = khmer
        } else {
            speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US")) ?? SFSpeechRecognizer()
        }
    }

    func requestAndStart(onResult: @escaping (String) -> Void) {
        errorMessage = nil
        recognizedText = ""

        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard authStatus == .authorized else {
                    self.errorMessage = "សូមអនុញ្ញាតសិទ្ធិ Speech Recognition ក្នុង Settings"
                    return
                }
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    DispatchQueue.main.async {
                        if granted {
                            self.startRecording(onResult: onResult)
                        } else {
                            self.errorMessage = "សូមអនុញ្ញាតសិទ្ធិមីក្រូហ្វូន (Microphone) ដើម្បីស្វែងរកដោយសំឡេង"
                        }
                    }
                }
            }
        }
    }

    private func startRecording(onResult: @escaping (String) -> Void) {
        stop()

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            errorMessage = "ឧបករណ៍មិនគាំទ្រការស្វែងរកដោយសំឡេងទេ"
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                request.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()
            isListening = true

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                guard let self = self else { return }
                if let result = result {
                    DispatchQueue.main.async {
                        self.recognizedText = result.bestTranscription.formattedString
                    }
                    if result.isFinal {
                        let finalQuery = result.bestTranscription.formattedString
                        DispatchQueue.main.async {
                            self.stop()
                            if !finalQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                onResult(finalQuery)
                            }
                        }
                    }
                }
                if error != nil {
                    DispatchQueue.main.async {
                        let text = self.recognizedText.trimmingCharacters(in: .whitespacesAndNewlines)
                        self.stop()
                        if !text.isEmpty {
                            onResult(text)
                        }
                    }
                }
            }
        } catch {
            errorMessage = "មិនអាចបើកមីក្រូហ្វូនបានទេ"
            stop()
        }
    }

    func stop() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isListening = false
        AudioSessionManager.shared.configureForPlayback()
    }
}
