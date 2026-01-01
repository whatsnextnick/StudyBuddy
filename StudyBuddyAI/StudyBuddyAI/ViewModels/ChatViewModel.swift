//
//  ChatViewModel.swift
//  StudyBuddyAI
//
//  Main business logic for AI chat functionality
//

import Foundation
import SwiftUI
import Observation
import os.log

// MARK: - Chat View Model

@MainActor
@Observable
final class ChatViewModel {
    // MARK: - Dependencies

    private let aiManager: TinyLMManager
    private let sessionRepository: HomeworkSessionRepository
    private let questionRepository: QuestionHistoryRepository

    private let logger = Logger(subsystem: "com.studybuddy.viewmodel", category: "Chat")

    // MARK: - State

    var messages: [ChatMessage] = []
    var currentMessage: String = ""
    var isProcessing = false
    var errorMessage: String?
    var isHintMode = false

    var currentSession: HomeworkSession?
    var currentStudent: StudentProfile?
    var currentSubject: Subject = .math

    // Session timer
    private var sessionStartTime: Date?
    private var sessionTimer: Timer?
    var sessionDuration: TimeInterval = 0

    // MARK: - Initialization

    init(
        aiManager: TinyLMManager,
        sessionRepository: HomeworkSessionRepository,
        questionRepository: QuestionHistoryRepository
    ) {
        self.aiManager = aiManager
        self.sessionRepository = sessionRepository
        self.questionRepository = questionRepository
    }

    // MARK: - Session Management

    func startSession(for student: StudentProfile, subject: Subject) {
        currentStudent = student
        currentSubject = subject
        sessionStartTime = Date()

        let session = HomeworkSession(
            subject: subject,
            sessionType: .textChat
        )

        do {
            try sessionRepository.create(session, for: student)
            currentSession = session
            logger.info("Chat session started for \(student.name) in \(subject.rawValue)")

            // Add welcome message
            addSystemMessage(getWelcomeMessage(for: student.gradeLevel))

            // Start session timer
            startSessionTimer()

        } catch {
            logger.error("Failed to create session: \(error.localizedDescription)")
            errorMessage = "Failed to start session"
        }
    }

    func endSession() {
        guard let session = currentSession else { return }

        do {
            try sessionRepository.endSession(session)
            logger.info("Chat session ended. Duration: \(session.durationMinutes) minutes")

            // Stop session timer
            stopSessionTimer()

            // Clear state
            currentSession = nil
            messages.removeAll()

        } catch {
            logger.error("Failed to end session: \(error.localizedDescription)")
        }
    }

    // MARK: - Message Handling

    func sendMessage() async {
        guard !currentMessage.isEmpty,
              let student = currentStudent,
              let session = currentSession else { return }

        let userMessage = currentMessage
        currentMessage = ""

        // Add user message to UI
        let userChatMessage = ChatMessage(
            content: userMessage,
            isFromStudent: true
        )
        messages.append(userChatMessage)

        // Update session stats
        session.questionsAsked += 1

        isProcessing = true
        errorMessage = nil

        do {
            // Get AI response
            let response = try await aiManager.generateResponse(
                for: userMessage,
                gradeLevel: student.gradeLevel,
                subject: currentSubject,
                isHintMode: isHintMode
            )

            // Add AI response to UI
            let aiChatMessage = ChatMessage(
                content: response,
                isFromStudent: false,
                isHint: isHintMode
            )
            messages.append(aiChatMessage)

            // Update session stats
            if isHintMode {
                session.hintsUsed += 1
            } else {
                session.problemsSolved += 1
            }

            // Save to question history
            let questionHistory = QuestionHistory(
                question: userMessage,
                answer: response,
                isHint: isHintMode,
                subject: currentSubject
            )

            try questionRepository.create(questionHistory, for: session)

            // Haptic feedback
            provideHapticFeedback()

            logger.info("Question and answer saved to history")

        } catch {
            logger.error("Failed to get AI response: \(error.localizedDescription)")
            errorMessage = error.localizedDescription

            // Add error message to chat
            let errorChatMessage = ChatMessage(
                content: "Sorry, I had trouble understanding that. Can you try asking in a different way?",
                isFromStudent: false
            )
            messages.append(errorChatMessage)
        }

        isProcessing = false
    }

    func addPhotoAttachment(imageURL: String, detectedText: String) {
        let photoMessage = ChatMessage(
            content: "Photo shared",
            isFromStudent: true,
            attachmentType: .photo,
            attachmentURL: imageURL
        )
        messages.append(photoMessage)

        // Auto-populate message with detected text if available
        if !detectedText.isEmpty {
            currentMessage = "Can you help me with this problem: \(detectedText)"
        }
    }

    func addVoiceAttachment(audioURL: String, transcript: String) {
        let voiceMessage = ChatMessage(
            content: transcript,
            isFromStudent: true,
            attachmentType: .voice,
            attachmentURL: audioURL
        )
        messages.append(voiceMessage)

        // Auto-send the voice transcript
        currentMessage = transcript
        Task {
            await sendMessage()
        }
    }

    func toggleHintMode() {
        isHintMode.toggle()
        logger.info("Hint mode: \(isHintMode)")
    }

    // MARK: - Private Helpers

    private func addSystemMessage(_ message: String) {
        let systemMessage = ChatMessage(
            content: message,
            isFromStudent: false
        )
        messages.append(systemMessage)
    }

    private func getWelcomeMessage(for gradeLevel: GradeLevel) -> String {
        switch gradeLevel {
        case .kindergarten:
            return "Hi there! I'm your homework helper! What would you like to learn about today? 🌟"
        case .first, .second:
            return "Hello! I'm here to help with your homework! Ask me anything about math, reading, or science! 📚"
        case .third, .fourth, .fifth:
            return "Welcome! I'm your AI tutor ready to help with any homework questions. What are you working on? 🎓"
        }
    }

    private func startSessionTimer() {
        sessionTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, let startTime = self.sessionStartTime else { return }

            self.sessionDuration = Date().timeIntervalSince(startTime)

            // Check for time limit warning (18 minutes = 90% of 20-minute limit)
            if self.sessionDuration >= 1080, let student = self.currentStudent {
                if self.sessionDuration.truncatingRemainder(dividingBy: 60) < 1 {
                    // Every minute after 18 minutes, remind about break
                    self.addSystemMessage("You've been studying for \(Int(self.sessionDuration / 60)) minutes. Remember to take a break soon! 🌈")
                }
            }
        }
    }

    private func stopSessionTimer() {
        sessionTimer?.invalidate()
        sessionTimer = nil
        sessionDuration = 0
        sessionStartTime = nil
    }

    private func provideHapticFeedback() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    // MARK: - Cleanup

    func cleanup() {
        stopSessionTimer()
        messages.removeAll()
        currentMessage = ""
        currentSession = nil
    }
}

// MARK: - Subject Change

extension ChatViewModel {
    func changeSubject(to subject: Subject) {
        guard subject != currentSubject else { return }

        currentSubject = subject
        logger.info("Subject changed to \(subject.rawValue)")

        addSystemMessage("Great! Let's switch to \(subject.rawValue). What would you like to know?")

        // End current session and start new one if student is set
        if let student = currentStudent {
            endSession()
            startSession(for: student, subject: subject)
        }
    }
}
