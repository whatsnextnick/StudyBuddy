//
//  AIChatView.swift
//  StudyBuddyAI
//
//  Complete AI chat interface with message bubbles and input controls
//

import SwiftUI
import SwiftData
import PhotosUI

struct AIChatView: View {
    @Bindable var coordinator: AppCoordinator
    @Environment(\.modelContext) private var modelContext
    @Environment(\.showProgressAction) private var showProgressAction

    @State private var viewModel: ChatViewModel?
    @State private var showingPhotosPicker = false
    @State private var showingSubjectPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showCelebration = false

    var body: some View {
        NavigationStack {
            ZStack {
                VStack(spacing: 0) {
                    if let vm = viewModel {
                        // Subject selector
                        SubjectPickerBar(
                            selectedSubject: vm.currentSubject,
                            onSubjectChange: { subject in
                                vm.changeSubject(to: subject)
                            }
                        )
                        .environment(\.studentGradeLevel, coordinator.currentStudent?.gradeLevel)

                    // Chat messages
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 16) {
                                ForEach(vm.messages) { message in
                                    VStack(alignment: .leading, spacing: 8) {
                                        MessageBubbleView(message: message)

                                        // Quick Reply Buttons
                                        if !message.isFromStudent, let quickReplies = message.quickReplies {
                                            QuickReplyButtons(
                                                replies: quickReplies,
                                                onReplyTap: { reply in
                                                    vm.handleQuickReply(reply)
                                                }
                                            )
                                        }

                                        // Suggested Questions
                                        if !message.isFromStudent, let questions = message.suggestedQuestions {
                                            SuggestedQuestionsView(
                                                questions: questions,
                                                onQuestionTap: { question in
                                                    vm.handleSuggestedQuestion(question)
                                                }
                                            )
                                        }
                                    }
                                    .id(message.id)
                                }

                                if vm.isProcessing {
                                    TypingIndicatorView()
                                }
                            }
                            .padding()
                        }
                        .onChange(of: vm.messages.count) { _, _ in
                            if let lastMessage = vm.messages.last {
                                withAnimation {
                                    proxy.scrollTo(lastMessage.id, anchor: .bottom)
                                }
                            }
                        }
                    }

                    // Input area
                    ChatInputView(
                        viewModel: vm,
                        onPhotoTap: { showingPhotosPicker = true }
                    )
                } else {
                    ContentUnavailableView(
                        "Ready to Start",
                        systemImage: "message.fill",
                        description: Text("Choose a subject to begin your homework session")
                    )
                }
                }
                .navigationTitle("AI Tutor")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            showProgressAction()
                        } label: {
                            Image(systemName: "chart.bar.fill")
                                .foregroundStyle(.purple)
                        }
                    }

                    ToolbarItem(placement: .topBarTrailing) {
                        if let vm = viewModel {
                            HintModeToggle(isHintMode: vm.isHintMode) {
                                vm.toggleHintMode()
                            }
                        }
                    }
                }
                .photosPicker(
                    isPresented: $showingPhotosPicker,
                    selection: $selectedPhotoItem,
                    matching: .images
                )
                .onChange(of: selectedPhotoItem) { _, newItem in
                    Task {
                        await handlePhotoSelection(newItem)
                    }
                }
                .onAppear {
                    setupViewModel()
                }

                // Celebration overlay
                if showCelebration {
                    ConfettiView()
                        .allowsHitTesting(false)
                }
            }
            .environment(\.celebrationTrigger, CelebrationTrigger {
                triggerCelebration()
            })
        }
    }

    private func triggerCelebration() {
        showCelebration = true
        // Heavy haptic feedback
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)

        // Auto-hide after 3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            showCelebration = false
        }
    }

    private func setupViewModel() {
        guard let student = coordinator.currentStudent else { return }

        let aiManager = TinyLMManager.shared
        let sessionRepository = HomeworkSessionRepository(modelContext: modelContext)
        let questionRepository = QuestionHistoryRepository(modelContext: modelContext)

        let vm = ChatViewModel(
            aiManager: aiManager,
            sessionRepository: sessionRepository,
            questionRepository: questionRepository
        )

        // Connect celebration callback
        vm.onCelebration = {
            self.triggerCelebration()
        }

        vm.startSession(for: student, subject: .math)
        viewModel = vm
    }

    private func handlePhotoSelection(_ item: PhotosPickerItem?) async {
        guard let item = item,
              let data = try? await item.loadTransferable(type: Data.self),
              let uiImage = UIImage(data: data) else { return }

        // Process the photo with Vision
        let photoHelper = HomeworkPhotoHelper()

        do {
            let result = try await photoHelper.recognizeText(in: uiImage)

            // Save the image
            let imageURL = try photoHelper.saveImageToDocuments(uiImage, withName: "homework_\(Date().timeIntervalSince1970)")

            // Add to chat
            viewModel?.addPhotoAttachment(
                imageURL: imageURL.absoluteString,
                detectedText: result.fullText
            )

        } catch {
            print("Photo processing error: \(error.localizedDescription)")
        }
    }
}

// MARK: - Subject Picker Bar

struct SubjectPickerBar: View {
    let selectedSubject: Subject
    let onSubjectChange: (Subject) -> Void
    @Environment(\.studentGradeLevel) private var gradeLevel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Subject.allCases, id: \.self) { subject in
                    SubjectChip(
                        subject: subject,
                        isSelected: subject == selectedSubject,
                        isSimpleMode: shouldUseSimpleMode,
                        action: { onSubjectChange(subject) }
                    )
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
    }

    private var shouldUseSimpleMode: Bool {
        if let grade = gradeLevel {
            return grade == .kindergarten || grade == .first || grade == .second
        }
        return false
    }
}

struct SubjectChip: View {
    let subject: Subject
    let isSelected: Bool
    let isSimpleMode: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if isSimpleMode {
                // Simple mode: just big emoji
                Text(subjectEmoji)
                    .font(.system(size: 32))
                    .padding(12)
                    .background {
                        Circle()
                            .fill(isSelected ? subjectColor.opacity(0.3) : Color(.systemGray6))
                    }
                    .overlay {
                        if isSelected {
                            Circle()
                                .stroke(subjectColor, lineWidth: 3)
                        }
                    }
            } else {
                // Normal mode: icon + text
                HStack(spacing: 6) {
                    Image(systemName: subject.iconName)
                        .font(.caption)

                    Text(subject.rawValue)
                        .font(.subheadline.bold())
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background {
                    Capsule()
                        .fill(isSelected ? subjectColor : Color(.systemGray6))
                }
                .foregroundStyle(isSelected ? .white : .primary)
            }
        }
    }

    private var subjectColor: Color {
        switch subject {
        case .math: return .blue
        case .reading: return .green
        case .science: return .purple
        case .writing: return .orange
        case .socialStudies: return .red
        }
    }

    private var subjectEmoji: String {
        switch subject {
        case .math: return "🔢"
        case .reading: return "📚"
        case .science: return "🔬"
        case .writing: return "✏️"
        case .socialStudies: return "🌍"
        }
    }
}

// MARK: - Message Bubble View

struct MessageBubbleView: View {
    let message: ChatMessage
    @State private var speechSynthesizer = SpeechSynthesizer()

    var body: some View {
        HStack {
            if message.isFromStudent {
                Spacer(minLength: 50)
            }

            VStack(alignment: message.isFromStudent ? .trailing : .leading, spacing: 4) {
                // Attachment preview
                if let attachmentType = message.attachmentType {
                    AttachmentPreview(type: attachmentType, url: message.attachmentURL)
                }

                // Message text with read aloud button
                HStack(spacing: 8) {
                    Text(message.content)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)

                    // Read aloud button (only for AI messages)
                    if !message.isFromStudent {
                        Button(action: {
                            speechSynthesizer.speak(message.content)
                        }) {
                            Image(systemName: speechSynthesizer.isSpeaking ? "speaker.wave.2.fill" : "speaker.wave.2")
                                .font(.caption)
                                .foregroundStyle(.purple)
                                .padding(.trailing, 12)
                        }
                    }
                }
                .background {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(message.isFromStudent ? Color.blue : Color(.systemGray5))
                }
                .foregroundStyle(message.isFromStudent ? .white : .primary)

                // Hint badge
                if message.isHint {
                    HStack(spacing: 4) {
                        Image(systemName: "lightbulb.fill")
                            .font(.caption2)

                        Text("Hint")
                            .font(.caption2.bold())
                    }
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background {
                        Capsule()
                            .fill(.orange.opacity(0.1))
                    }
                }

                // Timestamp
                Text(message.timestamp.formatted(date: .omitted, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if !message.isFromStudent {
                Spacer(minLength: 50)
            }
        }
    }
}

// MARK: - Attachment Preview

struct AttachmentPreview: View {
    let type: ChatMessage.AttachmentType
    let url: String?

    var body: some View {
        Group {
            switch type {
            case .photo:
                if let urlString = url, let url = URL(string: urlString),
                   let photoHelper = HomeworkPhotoHelper().loadImageFromDocuments(at: url) {
                    Image(uiImage: photoHelper)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 200, height: 150)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    Image(systemName: "photo")
                        .font(.largeTitle)
                        .frame(width: 200, height: 150)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

            case .voice:
                HStack {
                    Image(systemName: "waveform")
                        .font(.title3)

                    Text("Voice message")
                        .font(.subheadline)
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }
}

// MARK: - Typing Indicator

struct TypingIndicatorView: View {
    @State private var animationPhase = 0

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(Color(.systemGray3))
                    .frame(width: 8, height: 8)
                    .scaleEffect(animationPhase == index ? 1.2 : 1.0)
                    .animation(
                        .easeInOut(duration: 0.6).repeatForever(),
                        value: animationPhase
                    )
            }
        }
        .padding()
        .background {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemGray6))
        }
        .onAppear {
            Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in
                animationPhase = (animationPhase + 1) % 3
            }
        }
    }
}

// MARK: - Chat Input View

struct ChatInputView: View {
    @Bindable var viewModel: ChatViewModel
    let onPhotoTap: () -> Void

    @FocusState private var isInputFocused: Bool
    @State private var voiceManager = VoiceSessionManager()
    @State private var showingVoiceRecording = false
    @State private var isRecording = false

    var body: some View {
        VStack(spacing: 0) {
            // Voice recording indicator
            if showingVoiceRecording {
                VoiceRecordingIndicator(
                    isRecording: isRecording,
                    transcript: voiceManager.currentTranscript,
                    onCancel: { cancelVoiceRecording() },
                    onDone: { finishVoiceRecording() }
                )
            }

            Divider()

            HStack(alignment: .bottom, spacing: 12) {
                // Photo button
                Button(action: onPhotoTap) {
                    Image(systemName: "photo")
                        .font(.title3)
                        .foregroundStyle(.green)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)

                // Microphone button
                Button(action: { toggleVoiceRecording() }) {
                    Image(systemName: isRecording ? "mic.fill" : "mic")
                        .font(.title3)
                        .foregroundStyle(isRecording ? .red : .orange)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)

                // Text input
                TextField("Ask a question...", text: $viewModel.currentMessage, axis: .vertical)
                    .textFieldStyle(.plain)
                    .padding(10)
                    .background {
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color(.systemGray6))
                    }
                    .focused($isInputFocused)
                    .lineLimit(1...5)
                    .disabled(showingVoiceRecording)

                // Send button
                Button {
                    Task {
                        await viewModel.sendMessage()
                    }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(viewModel.currentMessage.isEmpty ? .gray : .blue)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.currentMessage.isEmpty || viewModel.isProcessing || showingVoiceRecording)
            }
            .padding()
        }
        .background(Color(.systemBackground))
    }

    // MARK: - Voice Recording

    private func toggleVoiceRecording() {
        if isRecording {
            Task {
                await stopVoiceRecording()
            }
        } else {
            Task {
                await startVoiceRecording()
            }
        }
    }

    private func startVoiceRecording() async {
        do {
            try await voiceManager.requestPermissions()
            try await voiceManager.startRecording()
            isRecording = true
            showingVoiceRecording = true
        } catch {
            print("Failed to start recording: \(error)")
        }
    }

    private func stopVoiceRecording() async {
        guard isRecording else { return }

        do {
            let (audioURL, transcript, _) = try await voiceManager.stopRecording()
            isRecording = false

            // Add to chat
            if !transcript.isEmpty {
                viewModel.addVoiceAttachment(
                    audioURL: audioURL.absoluteString,
                    transcript: transcript
                )
            }
        } catch {
            print("Failed to stop recording: \(error)")
        }

        showingVoiceRecording = false
    }

    private func cancelVoiceRecording() {
        isRecording = false
        showingVoiceRecording = false
    }

    private func finishVoiceRecording() {
        Task {
            await stopVoiceRecording()
        }
    }
}

// MARK: - Voice Recording Indicator

struct VoiceRecordingIndicator: View {
    let isRecording: Bool
    let transcript: String
    let onCancel: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                // Recording indicator
                HStack(spacing: 8) {
                    Circle()
                        .fill(isRecording ? Color.red : Color.gray)
                        .frame(width: 12, height: 12)
                        .scaleEffect(isRecording ? 1.2 : 1.0)
                        .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: isRecording)

                    Text(isRecording ? "Recording..." : "Processing...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Action buttons
                HStack(spacing: 16) {
                    Button("Cancel") {
                        onCancel()
                    }
                    .font(.subheadline)
                    .foregroundStyle(.red)

                    Button("Done") {
                        onDone()
                    }
                    .font(.subheadline.bold())
                    .foregroundStyle(.blue)
                    .disabled(!isRecording)
                }
            }

            // Live transcript
            if !transcript.isEmpty {
                Text(transcript)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray6))
                    }
            }
        }
        .padding()
        .background(Color(.systemBackground))
    }
}

// MARK: - Hint Mode Toggle

struct HintModeToggle: View {
    let isHintMode: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: isHintMode ? "lightbulb.fill" : "lightbulb")

                Text(isHintMode ? "Hint" : "Answer")
                    .font(.caption.bold())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background {
                Capsule()
                    .fill(isHintMode ? Color.orange.opacity(0.2) : Color.green.opacity(0.2))
            }
            .foregroundStyle(isHintMode ? .orange : .green)
        }
    }
}

// MARK: - Quick Reply Buttons

struct QuickReplyButtons: View {
    let replies: [ChatMessage.QuickReply]
    let onReplyTap: (ChatMessage.QuickReply) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(replies) { reply in
                Button(action: {
                    onReplyTap(reply)
                }) {
                    HStack(spacing: 4) {
                        Text(reply.emoji)
                            .font(.caption)

                        Text(reply.text)
                            .font(.caption.bold())
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background {
                        Capsule()
                            .fill(Color(.systemGray6))
                    }
                    .foregroundStyle(.primary)
                }
            }
        }
        .padding(.leading, 12)
    }
}

// MARK: - Suggested Questions

struct SuggestedQuestionsView: View {
    let questions: [ChatMessage.SuggestedQuestion]
    let onQuestionTap: (ChatMessage.SuggestedQuestion) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Try asking:")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.leading, 12)

            ForEach(questions) { question in
                Button(action: {
                    onQuestionTap(question)
                }) {
                    HStack(spacing: 8) {
                        Text(question.emoji)
                            .font(.title3)

                        Text(question.text)
                            .font(.subheadline)
                            .foregroundStyle(.primary)

                        Spacer()

                        Image(systemName: "arrow.right.circle.fill")
                            .foregroundStyle(.purple)
                    }
                    .padding()
                    .background {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray6))
                    }
                }
            }
        }
        .padding(.leading, 12)
    }
}

// MARK: - Environment Keys

private struct StudentGradeLevelKey: EnvironmentKey {
    static let defaultValue: GradeLevel? = nil
}

extension EnvironmentValues {
    var studentGradeLevel: GradeLevel? {
        get { self[StudentGradeLevelKey.self] }
        set { self[StudentGradeLevelKey.self] = newValue }
    }
}

struct CelebrationTrigger {
    let action: () -> Void

    func callAsFunction() {
        action()
    }
}

private struct CelebrationTriggerKey: EnvironmentKey {
    static let defaultValue = CelebrationTrigger { }
}

extension EnvironmentValues {
    var celebrationTrigger: CelebrationTrigger {
        get { self[CelebrationTriggerKey.self] }
        set { self[CelebrationTriggerKey.self] = newValue }
    }
}

// MARK: - Speech Synthesizer

import AVFoundation

@Observable
class SpeechSynthesizer: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    var isSpeaking = false

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) {
        // Stop any ongoing speech
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
            isSpeaking = false
            return
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.5 // Slower for kids
        utterance.pitchMultiplier = 1.1 // Slightly higher pitch, friendlier

        synthesizer.speak(utterance)
        isSpeaking = true
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        isSpeaking = true
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        isSpeaking = false
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        isSpeaking = false
    }
}

// MARK: - Preview

#Preview {
    AIChatView(coordinator: AppCoordinator())
        .modelContainer(for: [StudentProfile.self, HomeworkSession.self])
}
