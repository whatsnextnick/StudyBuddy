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

    @State private var viewModel: ChatViewModel?
    @State private var showingPhotosPicker = false
    @State private var showingSubjectPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let vm = viewModel {
                    // Subject selector
                    SubjectPickerBar(
                        selectedSubject: vm.currentSubject,
                        onSubjectChange: { subject in
                            vm.changeSubject(to: subject)
                        }
                    )

                    // Chat messages
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 16) {
                                ForEach(vm.messages) { message in
                                    MessageBubbleView(message: message)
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

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Subject.allCases, id: \.self) { subject in
                    SubjectChip(
                        subject: subject,
                        isSelected: subject == selectedSubject,
                        action: { onSubjectChange(subject) }
                    )
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
    }
}

struct SubjectChip: View {
    let subject: Subject
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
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

    private var subjectColor: Color {
        switch subject {
        case .math: return .blue
        case .reading: return .green
        case .science: return .purple
        case .writing: return .orange
        case .socialStudies: return .red
        }
    }
}

// MARK: - Message Bubble View

struct MessageBubbleView: View {
    let message: ChatMessage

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

                // Message text
                Text(message.content)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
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

    var body: some View {
        VStack(spacing: 0) {
            Divider()

            HStack(alignment: .bottom, spacing: 12) {
                // Photo button
                Button(action: onPhotoTap) {
                    Image(systemName: "photo")
                        .font(.title3)
                        .foregroundStyle(.blue)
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
                .disabled(viewModel.currentMessage.isEmpty || viewModel.isProcessing)
            }
            .padding()
        }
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

// MARK: - Preview

#Preview {
    AIChatView(coordinator: AppCoordinator())
        .modelContainer(for: [StudentProfile.self, HomeworkSession.self])
}
