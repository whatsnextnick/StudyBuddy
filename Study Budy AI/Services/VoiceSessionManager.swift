//
//  VoiceSessionManager.swift
//  StudyBuddyCore
//
//  Complete voice recording, speech recognition, and text-to-speech system
//

import Foundation
import AVFoundation
import Speech
import Observation
import os.log

// MARK: - Voice Error Types

enum VoiceError: LocalizedError {
    case microphonePermissionDenied
    case speechRecognitionPermissionDenied
    case speechRecognitionNotAvailable
    case audioSessionSetupFailed(String)
    case recordingFailed(String)
    case recognitionFailed(String)
    case speechSynthesisFailed(String)
    case noActiveRecording

    var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Please allow microphone access in Settings"
        case .speechRecognitionPermissionDenied:
            return "Please allow speech recognition in Settings"
        case .speechRecognitionNotAvailable:
            return "Speech recognition is not available"
        case .audioSessionSetupFailed(let message):
            return "Audio setup failed: \(message)"
        case .recordingFailed(let message):
            return "Recording failed: \(message)"
        case .recognitionFailed(let message):
            return "Speech recognition failed: \(message)"
        case .speechSynthesisFailed(let message):
            return "Speech synthesis failed: \(message)"
        case .noActiveRecording:
            return "No active recording to stop"
        }
    }
}

// MARK: - Voice Session State

enum VoiceSessionState: Equatable {
    case idle
    case preparing
    case recording
    case processing
    case speaking
    case error(String)
}

// MARK: - Voice Session Manager

@Observable
final class VoiceSessionManager: NSObject {
    // MARK: - Properties

    private let logger = Logger(subsystem: "com.studybuddy.voice", category: "VoiceSession")

    // Audio Recording
    private var audioEngine: AVAudioEngine?
    private var audioRecorder: AVAudioRecorder?
    private var audioPlayer: AVAudioPlayer?
    private var recordingURL: URL?

    // Speech Recognition
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    // Text-to-Speech
    private var speechSynthesizer: AVSpeechSynthesizer?

    // Voice Activity Detection
    private var silenceTimer: Timer?
    private var currentVolume: Float = 0.0
    private let silenceThreshold: Float = 0.05
    private let silenceTimeout: TimeInterval = 2.0

    // State
    var state: VoiceSessionState = .idle
    var currentTranscript: String = ""
    var isRecording: Bool = false
    var audioLevels: [Float] = []
    var recordingDuration: TimeInterval = 0.0

    // MARK: - Initialization

    override init() {
        super.init()
        setupAudioSession()
        setupSpeechRecognizer()
        setupSpeechSynthesizer()
    }

    // MARK: - Setup Methods

    private func setupAudioSession() {
        let audioSession = AVAudioSession.sharedInstance()

        do {
            try audioSession.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
            logger.info("Audio session configured successfully")
        } catch {
            logger.error("Failed to setup audio session: \(error.localizedDescription)")
        }
    }

    private func setupSpeechRecognizer() {
        speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
        speechRecognizer?.defaultTaskHint = .dictation
    }

    private func setupSpeechSynthesizer() {
        speechSynthesizer = AVSpeechSynthesizer()
        speechSynthesizer?.delegate = self
    }

    // MARK: - Permission Handling

    func requestPermissions() async throws {
        // Request microphone permission
        let micPermission = await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
        guard micPermission else {
            throw VoiceError.microphonePermissionDenied
        }

        // Request speech recognition permission
        let speechPermission = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }

        guard speechPermission else {
            throw VoiceError.speechRecognitionPermissionDenied
        }

        logger.info("All voice permissions granted")
    }

    // MARK: - Recording Control

    func startRecording() async throws {
        guard !isRecording else { return }

        state = .preparing
        logger.info("Starting voice recording")

        // Ensure permissions
        try await requestPermissions()

        // Setup recording file
        let fileName = "recording_\(Date().timeIntervalSince1970).m4a"
        let documentPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        recordingURL = documentPath.appendingPathComponent(fileName)

        // Configure audio recorder
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        do {
            guard let url = recordingURL else {
                throw VoiceError.recordingFailed("Invalid recording URL")
            }

            audioRecorder = try AVAudioRecorder(url: url, settings: settings)
            audioRecorder?.delegate = self
            audioRecorder?.isMeteringEnabled = true

            // Start recording
            guard audioRecorder?.record() == true else {
                throw VoiceError.recordingFailed("Failed to start recording")
            }

            isRecording = true
            state = .recording
            currentTranscript = ""

            // Start real-time speech recognition
            try startRealTimeSpeechRecognition()

            // Start monitoring audio levels
            startMonitoringAudioLevels()

            logger.info("Recording started successfully")

        } catch {
            state = .error(error.localizedDescription)
            throw VoiceError.recordingFailed(error.localizedDescription)
        }
    }

    func stopRecording() async throws -> (audioURL: URL, transcript: String, duration: TimeInterval) {
        guard isRecording, let recorder = audioRecorder else {
            throw VoiceError.noActiveRecording
        }

        logger.info("Stopping voice recording")

        // Stop monitoring
        stopMonitoringAudioLevels()

        // Stop speech recognition
        stopRealTimeSpeechRecognition()

        // Stop recording
        recorder.stop()
        isRecording = false

        let duration = recorder.currentTime
        recordingDuration = duration

        state = .processing

        guard let url = recordingURL else {
            throw VoiceError.recordingFailed("No recording URL available")
        }

        // If we don't have a transcript yet, process the audio file
        if currentTranscript.isEmpty {
            currentTranscript = try await transcribeAudioFile(url)
        }

        state = .idle
        logger.info("Recording stopped. Duration: \(duration)s, Transcript length: \(self.currentTranscript.count)")

        return (url, currentTranscript, duration)
    }

    // MARK: - Speech Recognition

    private func startRealTimeSpeechRecognition() throws {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            throw VoiceError.speechRecognitionNotAvailable
        }

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()

        guard let recognitionRequest = recognitionRequest else {
            throw VoiceError.recognitionFailed("Could not create recognition request")
        }

        recognitionRequest.shouldReportPartialResults = true
        recognitionRequest.requiresOnDeviceRecognition = true // On-device recognition

        recognitionTask = recognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            guard let self = self else { return }

            if let result = result {
                self.currentTranscript = result.bestTranscription.formattedString
                logger.info("Transcript updated: \(self.currentTranscript)")

                // Voice activity detection
                if result.isFinal {
                    self.handleSpeechEnded()
                }
            }

            if let error = error {
                logger.error("Recognition error: \(error.localizedDescription)")
                self.stopRealTimeSpeechRecognition()
            }
        }

        // Setup audio engine for recognition
        audioEngine = AVAudioEngine()
        let inputNode = audioEngine?.inputNode

        guard let inputNode = inputNode else {
            throw VoiceError.recognitionFailed("No audio input node")
        }

        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }

        audioEngine?.prepare()
        try audioEngine?.start()

        logger.info("Real-time speech recognition started")
    }

    private func stopRealTimeSpeechRecognition() {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)

        recognitionRequest = nil
        recognitionTask = nil
        audioEngine = nil

        logger.info("Real-time speech recognition stopped")
    }

    private func transcribeAudioFile(_ url: URL) async throws -> String {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            throw VoiceError.speechRecognitionNotAvailable
        }

        let request = SFSpeechURLRecognitionRequest(url: url)
        request.requiresOnDeviceRecognition = true

        return try await withCheckedThrowingContinuation { continuation in
            recognizer.recognitionTask(with: request) { result, error in
                if let error = error {
                    continuation.resume(throwing: VoiceError.recognitionFailed(error.localizedDescription))
                    return
                }

                if let result = result, result.isFinal {
                    continuation.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }

    // MARK: - Text-to-Speech

    func speak(_ text: String, voice: AVSpeechSynthesisVoice? = nil) async throws {
        guard let synthesizer = speechSynthesizer else {
            throw VoiceError.speechSynthesisFailed("Synthesizer not available")
        }

        state = .speaking
        logger.info("Speaking text: \(text.prefix(50))...")

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.5 // Slower for children
        utterance.pitchMultiplier = 1.1 // Slightly higher pitch for friendly tone
        utterance.volume = 1.0

        await withCheckedContinuation { continuation in
            synthesizer.speak(utterance)
            // Note: Actual completion handled by delegate
            continuation.resume()
        }
    }

    func stopSpeaking() {
        speechSynthesizer?.stopSpeaking(at: .immediate)
        state = .idle
    }

    // MARK: - Audio Level Monitoring

    private func startMonitoringAudioLevels() {
        Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] timer in
            guard let self = self, self.isRecording else {
                timer.invalidate()
                return
            }

            self.audioRecorder?.updateMeters()
            if let averagePower = self.audioRecorder?.averagePower(forChannel: 0) {
                // Convert dB to 0-1 scale
                let normalized = self.normalizeSoundLevel(averagePower)
                self.currentVolume = normalized
                self.audioLevels.append(normalized)

                // Keep only last 50 samples for visualization
                if self.audioLevels.count > 50 {
                    self.audioLevels.removeFirst()
                }
            }
        }
    }

    private func stopMonitoringAudioLevels() {
        audioLevels.removeAll()
        currentVolume = 0.0
    }

    private func normalizeSoundLevel(_ level: Float) -> Float {
        // Convert dB (-160 to 0) to 0-1 scale
        let minDb: Float = -80
        let normalized = max(0, (level - minDb) / (0 - minDb))
        return min(1, normalized)
    }

    // MARK: - Voice Activity Detection

    private func handleSpeechEnded() {
        // Reset silence timer
        silenceTimer?.invalidate()

        silenceTimer = Timer.scheduledTimer(withTimeInterval: silenceTimeout, repeats: false) { [weak self] _ in
            guard let self = self else { return }

            if self.isRecording {
                logger.info("Silence detected - auto-stopping recording")
                Task {
                    _ = try? await self.stopRecording()
                }
            }
        }
    }

    // MARK: - Utility Methods

    func cleanupOldRecordings(olderThan days: Int = 7) {
        let fileManager = FileManager.default
        let documentPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]

        do {
            let files = try fileManager.contentsOfDirectory(at: documentPath, includingPropertiesForKeys: [.creationDateKey])

            for file in files where file.pathExtension == "m4a" {
                let attributes = try fileManager.attributesOfItem(atPath: file.path)
                if let creationDate = attributes[.creationDate] as? Date {
                    let daysSinceCreation = Calendar.current.dateComponents([.day], from: creationDate, to: Date()).day ?? 0

                    if daysSinceCreation > days {
                        try fileManager.removeItem(at: file)
                        logger.info("Deleted old recording: \(file.lastPathComponent)")
                    }
                }
            }
        } catch {
            logger.error("Failed to cleanup recordings: \(error.localizedDescription)")
        }
    }

    func getAvailableVoices() -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en") }
    }
}

// MARK: - AVAudioRecorderDelegate

extension VoiceSessionManager: AVAudioRecorderDelegate {
    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        if flag {
            logger.info("Recording finished successfully")
        } else {
            logger.error("Recording failed")
            state = .error("Recording failed")
        }
    }

    func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        if let error = error {
            logger.error("Recording encode error: \(error.localizedDescription)")
            state = .error(error.localizedDescription)
        }
    }
}

// MARK: - AVSpeechSynthesizerDelegate

extension VoiceSessionManager: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        logger.info("Speech synthesis started")
        state = .speaking
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        logger.info("Speech synthesis finished")
        state = .idle
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        logger.info("Speech synthesis cancelled")
        state = .idle
    }
}
