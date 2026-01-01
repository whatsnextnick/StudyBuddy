//
//  VoiceConversationView.swift
//  StudyBuddyAI
//
//  Voice conversation interface with real-time waveform visualization
//

import SwiftUI
import AVFoundation

struct VoiceConversationView: View {
    @Bindable var coordinator: AppCoordinator
    @Environment(\.modelContext) private var modelContext

    @State private var voiceManager = VoiceSessionManager()
    @State private var aiManager = TinyLMManager.shared
    @State private var conversationHistory: [VoiceConversationItem] = []
    @State private var errorMessage: String?
    @State private var showingPermissionAlert = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // State display
                StateDisplayView(state: voiceManager.state)

                // Conversation history
                if !conversationHistory.isEmpty {
                    ConversationHistoryView(history: conversationHistory)
                }

                Spacer()

                // Waveform visualization
                WaveformView(audioLevels: voiceManager.audioLevels, isRecording: voiceManager.isRecording)

                // Current transcript
                if !voiceManager.currentTranscript.isEmpty {
                    TranscriptView(text: voiceManager.currentTranscript)
                }

                // Microphone button
                MicrophoneButton(
                    isRecording: voiceManager.isRecording,
                    state: voiceManager.state,
                    onTap: { handleMicrophoneTap() }
                )

                Spacer()
            }
            .padding()
            .navigationTitle("Voice Tutor")
            .alert("Permission Required", isPresented: $showingPermissionAlert) {
                Button("Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Please enable microphone and speech recognition permissions in Settings to use voice features.")
            }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK") { errorMessage = nil }
            } message: {
                if let error = errorMessage {
                    Text(error)
                }
            }
        }
    }

    // MARK: - Microphone Handling

    private func handleMicrophoneTap() {
        if voiceManager.isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        Task {
            do {
                try await voiceManager.startRecording()
            } catch {
                if error.localizedDescription.contains("permission") {
                    showingPermissionAlert = true
                } else {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func stopRecording() {
        Task {
            do {
                let result = try await voiceManager.stopRecording()

                // Add to conversation history
                let userItem = VoiceConversationItem(
                    text: result.transcript,
                    isFromUser: true,
                    audioURL: result.audioURL
                )
                conversationHistory.append(userItem)

                // Get AI response
                await processVoiceQuestion(result.transcript)

            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func processVoiceQuestion(_ question: String) async {
        guard let student = coordinator.currentStudent else { return }

        do {
            // Get AI response
            let response = try await aiManager.generateResponse(
                for: question,
                gradeLevel: student.gradeLevel,
                subject: .math,
                isHintMode: false
            )

            // Add AI response to history
            let aiItem = VoiceConversationItem(
                text: response,
                isFromUser: false
            )
            conversationHistory.append(aiItem)

            // Speak the response
            try await voiceManager.speak(response)

        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Voice Conversation Item

struct VoiceConversationItem: Identifiable {
    let id = UUID()
    let text: String
    let isFromUser: Bool
    let timestamp: Date
    let audioURL: URL?

    init(text: String, isFromUser: Bool, audioURL: URL? = nil) {
        self.text = text
        self.isFromUser = isFromUser
        self.timestamp = Date()
        self.audioURL = audioURL
    }
}

// MARK: - State Display View

struct StateDisplayView: View {
    let state: VoiceSessionState

    var body: some View {
        HStack(spacing: 8) {
            stateIcon
                .font(.title3)
                .foregroundStyle(stateColor)

            Text(stateText)
                .font(.headline)
                .foregroundStyle(stateColor)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background {
            Capsule()
                .fill(stateColor.opacity(0.1))
        }
    }

    private var stateIcon: Image {
        switch state {
        case .idle:
            return Image(systemName: "circle")
        case .preparing:
            return Image(systemName: "gear")
        case .recording:
            return Image(systemName: "waveform.circle.fill")
        case .processing:
            return Image(systemName: "hourglass")
        case .speaking:
            return Image(systemName: "speaker.wave.2.fill")
        case .error:
            return Image(systemName: "exclamationmark.triangle.fill")
        }
    }

    private var stateText: String {
        switch state {
        case .idle:
            return "Ready"
        case .preparing:
            return "Preparing..."
        case .recording:
            return "Listening..."
        case .processing:
            return "Processing..."
        case .speaking:
            return "Speaking..."
        case .error(let message):
            return "Error: \(message)"
        }
    }

    private var stateColor: Color {
        switch state {
        case .idle:
            return .gray
        case .preparing:
            return .orange
        case .recording:
            return .red
        case .processing:
            return .blue
        case .speaking:
            return .green
        case .error:
            return .red
        }
    }
}

// MARK: - Waveform View

struct WaveformView: View {
    let audioLevels: [Float]
    let isRecording: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            ForEach(Array(audioLevels.enumerated()), id: \.offset) { index, level in
                RoundedRectangle(cornerRadius: 2)
                    .fill(isRecording ? Color.red.gradient : Color.gray.gradient)
                    .frame(width: 3, height: CGFloat(level) * 100 + 4)
                    .animation(.easeInOut(duration: 0.1), value: level)
            }
        }
        .frame(height: 100)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemGray6))
        }
    }
}

// MARK: - Transcript View

struct TranscriptView: View {
    let text: String

    var body: some View {
        ScrollView {
            Text(text)
                .font(.title3)
                .multilineTextAlignment(.center)
                .padding()
        }
        .frame(maxHeight: 150)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        }
    }
}

// MARK: - Microphone Button

struct MicrophoneButton: View {
    let isRecording: Bool
    let state: VoiceSessionState
    let onTap: () -> Void

    @State private var isPulsing = false

    var body: some View {
        Button(action: onTap) {
            ZStack {
                // Pulsing ring
                if isRecording {
                    Circle()
                        .stroke(Color.red.opacity(0.3), lineWidth: 4)
                        .scaleEffect(isPulsing ? 1.4 : 1.0)
                        .opacity(isPulsing ? 0 : 1)
                }

                // Main button
                Circle()
                    .fill(buttonColor.gradient)
                    .frame(width: 120, height: 120)
                    .shadow(color: buttonColor.opacity(0.3), radius: 20, x: 0, y: 10)

                Image(systemName: buttonIcon)
                    .font(.system(size: 50))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .disabled(state == .processing || state == .speaking)
        .onChange(of: isRecording) { _, newValue in
            if newValue {
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: false)) {
                    isPulsing = true
                }
            } else {
                isPulsing = false
            }
        }
    }

    private var buttonColor: Color {
        if isRecording {
            return .red
        } else {
            switch state {
            case .idle:
                return .purple
            case .preparing, .processing:
                return .orange
            case .recording:
                return .red
            case .speaking:
                return .green
            case .error:
                return .gray
            }
        }
    }

    private var buttonIcon: String {
        switch state {
        case .idle:
            return "mic.fill"
        case .preparing:
            return "gear"
        case .recording:
            return "stop.fill"
        case .processing:
            return "hourglass"
        case .speaking:
            return "speaker.wave.2.fill"
        case .error:
            return "exclamationmark.triangle.fill"
        }
    }
}

// MARK: - Conversation History View

struct ConversationHistoryView: View {
    let history: [VoiceConversationItem]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(history) { item in
                    ConversationItemView(item: item)
                }
            }
        }
        .frame(maxHeight: 200)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        }
        .padding(.horizontal)
    }
}

struct ConversationItemView: View {
    let item: VoiceConversationItem

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.isFromUser ? "person.circle.fill" : "brain.head.profile")
                .font(.title2)
                .foregroundStyle(item.isFromUser ? .blue : .purple)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.isFromUser ? "You" : "AI Tutor")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text(item.timestamp.formatted(date: .omitted, time: .shortened))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Text(item.text)
                    .font(.subheadline)

                if let audioURL = item.audioURL {
                    HStack(spacing: 4) {
                        Image(systemName: "waveform")
                            .font(.caption2)

                        Text("Voice message")
                            .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .padding()
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(item.isFromUser ? Color.blue.opacity(0.1) : Color.purple.opacity(0.1))
        }
    }
}

// MARK: - Preview

#Preview {
    VoiceConversationView(coordinator: AppCoordinator())
}
