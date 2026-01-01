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

    // Frustration detection
    private var helpRequestCount = 0
    private var lastQuestionTopic: String?
    private var sameTopicCount = 0

    // Practice problem generation
    private var lastProblemType: ProblemType?
    private var lastProblemNumbers: [Int] = []

    enum ProblemType {
        case addition
        case subtraction
        case multiplication
        case division
        case wordProblem
        case reading
        case science
        case writing
    }

    // Celebration callback
    var onCelebration: (() -> Void)?

    // Daily challenges
    private let dailyChallengeKey = "dailyChallenge"
    private let streakCountKey = "dailyStreak"
    private let lastCompletionKey = "lastChallengeCompletion"
    var currentDailyChallenge: DailyChallenge?
    var dailyStreak: Int = 0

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

            // Load daily challenge
            loadDailyChallenge()

            // Add welcome message with suggested questions
            let welcomeMessage = ChatMessage(
                content: getWelcomeMessage(for: student.gradeLevel),
                isFromStudent: false,
                suggestedQuestions: getSuggestedQuestions(for: student.gradeLevel)
            )
            messages.append(welcomeMessage)

            // Show daily challenge if not completed
            if let challenge = currentDailyChallenge, !challenge.isCompleted {
                let streakText = dailyStreak > 0 ? " (🔥 \(dailyStreak)-day streak)" : ""
                let challengeMessage = ChatMessage(
                    content: "🌟 Today's Challenge\(streakText):\n\(challenge.question)",
                    isFromStudent: false
                )
                messages.append(challengeMessage)
            }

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

        // Check for frustration patterns
        detectFrustration(userMessage)

        // Extract problem type for practice generation
        extractProblemContext(userMessage)

        isProcessing = true
        errorMessage = nil

        do {
            // Get recent conversation history for context
            let recentHistory = messages.suffix(6).map { ($0.content, $0.isFromStudent) }

            // Get AI response with context
            let response = try await aiManager.generateResponse(
                for: userMessage,
                gradeLevel: student.gradeLevel,
                subject: currentSubject,
                isHintMode: isHintMode,
                conversationHistory: recentHistory
            )

            // Add AI response to UI with quick replies
            let aiChatMessage = ChatMessage(
                content: response,
                isFromStudent: false,
                isHint: isHintMode,
                quickReplies: getQuickReplies()
            )
            messages.append(aiChatMessage)

            // Update session stats
            if isHintMode {
                session.hintsUsed += 1
            } else {
                session.problemsSolved += 1
            }

            // Check if this answers the daily challenge
            if let challenge = currentDailyChallenge,
               !challenge.isCompleted,
               userMessage.lowercased().contains(challenge.question.lowercased().prefix(20)) {
                // They answered the daily challenge!
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    self.completeDailyChallenge()
                }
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
        logger.info("Hint mode: \(self.isHintMode)")
    }

    // MARK: - Quick Reply Handling

    func handleQuickReply(_ reply: ChatMessage.QuickReply) {
        logger.info("Quick reply tapped: \(reply.action.rawValue)")

        switch reply.action {
        case .understood:
            // User understands - reset frustration counters
            helpRequestCount = 0
            sameTopicCount = 0

            // Trigger celebration!
            onCelebration?()

            let encouragement = "Great job! 🎉 Ready for another question?"
            let encourageMessage = ChatMessage(
                content: encouragement,
                isFromStudent: false
            )
            messages.append(encourageMessage)

        case .needHelp:
            // User needs more help - track frustration
            helpRequestCount += 1

            if helpRequestCount >= 3 {
                // Frustration detected - offer break or simpler problem
                let frustrationMessage = "I can see this is tricky! 🤗 Would you like to try a simpler problem first, or take a quick break? Remember, learning takes time!"
                let frustrationChatMessage = ChatMessage(
                    content: frustrationMessage,
                    isFromStudent: false
                )
                messages.append(frustrationChatMessage)
                helpRequestCount = 0 // Reset counter
            } else {
                let helpMessage = "No problem! Let me explain it a different way. What part is confusing?"
                let helpChatMessage = ChatMessage(
                    content: helpMessage,
                    isFromStudent: false
                )
                messages.append(helpChatMessage)
            }

        case .tryAnother:
            // Generate a similar practice problem - reset help counter
            helpRequestCount = 0

            if let practiceProblem = generatePracticeProblem() {
                let practiceMessage = ChatMessage(
                    content: "Great! Let's try this one: \(practiceProblem) 🎯",
                    isFromStudent: false
                )
                messages.append(practiceMessage)
            } else {
                let practiceMessage = ChatMessage(
                    content: "Let's try another one! Ask me a similar question and I'll help you practice! 🎯",
                    isFromStudent: false
                )
                messages.append(practiceMessage)
            }

        case .takeBreak:
            // Encourage taking a break - reset all counters
            helpRequestCount = 0
            sameTopicCount = 0

            let breakMessage = "Good idea! Taking breaks helps your brain learn better. Come back when you're ready! 🌈"
            let breakChatMessage = ChatMessage(
                content: breakMessage,
                isFromStudent: false
            )
            messages.append(breakChatMessage)
        }

        provideHapticFeedback()
    }

    func handleSuggestedQuestion(_ question: ChatMessage.SuggestedQuestion) {
        // Auto-fill the message and switch to the subject
        currentMessage = question.text
        currentSubject = question.subject

        logger.info("Suggested question selected: \(question.text)")
        provideHapticFeedback()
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
            return "Hello! I'm here to help with your homework! Try asking me a question below! 📚"
        case .third, .fourth, .fifth:
            return "Welcome! I'm your AI tutor ready to help with any homework questions. What are you working on? 🎓"
        }
    }

    private func getSuggestedQuestions(for gradeLevel: GradeLevel) -> [ChatMessage.SuggestedQuestion] {
        switch gradeLevel {
        case .kindergarten, .first:
            return [
                ChatMessage.SuggestedQuestion(text: "What is 5 + 3?", emoji: "🔢", subject: .math),
                ChatMessage.SuggestedQuestion(text: "How do plants grow?", emoji: "🌱", subject: .science),
                ChatMessage.SuggestedQuestion(text: "What does 'big' mean?", emoji: "📖", subject: .reading)
            ]
        case .second, .third:
            return [
                ChatMessage.SuggestedQuestion(text: "What is 12 - 7?", emoji: "🔢", subject: .math),
                ChatMessage.SuggestedQuestion(text: "What is a noun?", emoji: "✏️", subject: .writing),
                ChatMessage.SuggestedQuestion(text: "Why do we need the sun?", emoji: "☀️", subject: .science)
            ]
        case .fourth, .fifth:
            return [
                ChatMessage.SuggestedQuestion(text: "What is 15 × 4?", emoji: "🔢", subject: .math),
                ChatMessage.SuggestedQuestion(text: "What's the main idea of a story?", emoji: "📚", subject: .reading),
                ChatMessage.SuggestedQuestion(text: "How does photosynthesis work?", emoji: "🔬", subject: .science)
            ]
        }
    }

    private func getQuickReplies() -> [ChatMessage.QuickReply] {
        [
            ChatMessage.QuickReply(text: "I get it!", emoji: "✅", action: .understood),
            ChatMessage.QuickReply(text: "Need more help", emoji: "🤔", action: .needHelp),
            ChatMessage.QuickReply(text: "Try another", emoji: "🎯", action: .tryAnother),
            ChatMessage.QuickReply(text: "Take a break", emoji: "😌", action: .takeBreak)
        ]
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

    // MARK: - Practice Problem Generation

    private func extractProblemContext(_ question: String) {
        let questionLower = question.lowercased()
        let numbers = extractNumbers(from: question)

        // Identify problem type and store context
        if questionLower.contains("add") || questionLower.contains("+") || questionLower.contains("plus") {
            lastProblemType = .addition
            lastProblemNumbers = numbers
        } else if questionLower.contains("subtract") || questionLower.contains("-") || questionLower.contains("minus") {
            lastProblemType = .subtraction
            lastProblemNumbers = numbers
        } else if questionLower.contains("multiply") || questionLower.contains("×") || questionLower.contains("times") {
            lastProblemType = .multiplication
            lastProblemNumbers = numbers
        } else if questionLower.contains("divide") || questionLower.contains("÷") || questionLower.contains("split") {
            lastProblemType = .division
            lastProblemNumbers = numbers
        } else {
            // Non-math problem
            lastProblemType = nil
            lastProblemNumbers = []
        }
    }

    private func generatePracticeProblem() -> String? {
        guard let problemType = lastProblemType,
              let gradeLevel = currentStudent?.gradeLevel else {
            return nil
        }

        switch problemType {
        case .addition:
            return generateAdditionProblem(gradeLevel: gradeLevel)
        case .subtraction:
            return generateSubtractionProblem(gradeLevel: gradeLevel)
        case .multiplication:
            return generateMultiplicationProblem(gradeLevel: gradeLevel)
        case .division:
            return generateDivisionProblem(gradeLevel: gradeLevel)
        default:
            return nil
        }
    }

    private func generateAdditionProblem(gradeLevel: GradeLevel) -> String {
        let (num1, num2) = generateNumberPair(for: gradeLevel, operation: .addition)
        let templates = [
            "What is \(num1) + \(num2)?",
            "If you have \(num1) apples and get \(num2) more, how many do you have?",
            "\(num1) plus \(num2) equals what?"
        ]
        return templates.randomElement() ?? "What is \(num1) + \(num2)?"
    }

    private func generateSubtractionProblem(gradeLevel: GradeLevel) -> String {
        let (num1, num2) = generateNumberPair(for: gradeLevel, operation: .subtraction)
        let templates = [
            "What is \(num1) - \(num2)?",
            "If you have \(num1) cookies and eat \(num2), how many are left?",
            "\(num1) minus \(num2) equals what?"
        ]
        return templates.randomElement() ?? "What is \(num1) - \(num2)?"
    }

    private func generateMultiplicationProblem(gradeLevel: GradeLevel) -> String {
        let (num1, num2) = generateNumberPair(for: gradeLevel, operation: .multiplication)
        let templates = [
            "What is \(num1) × \(num2)?",
            "If you have \(num1) groups of \(num2), how many total?",
            "\(num1) times \(num2) equals what?"
        ]
        return templates.randomElement() ?? "What is \(num1) × \(num2)?"
    }

    private func generateDivisionProblem(gradeLevel: GradeLevel) -> String {
        let (num1, num2) = generateNumberPair(for: gradeLevel, operation: .division)
        let templates = [
            "What is \(num1) ÷ \(num2)?",
            "If you split \(num1) items into \(num2) groups, how many in each?",
            "\(num1) divided by \(num2) equals what?"
        ]
        return templates.randomElement() ?? "What is \(num1) ÷ \(num2)?"
    }

    private func generateNumberPair(for gradeLevel: GradeLevel, operation: ProblemType) -> (Int, Int) {
        switch gradeLevel {
        case .kindergarten, .first:
            // Simple numbers 1-10
            let num1 = Int.random(in: 1...10)
            let num2 = Int.random(in: 1...10)
            if operation == .subtraction {
                return (max(num1, num2), min(num1, num2)) // Ensure positive result
            } else if operation == .division {
                let divisor = Int.random(in: 2...5)
                return (divisor * Int.random(in: 2...5), divisor) // Ensure even division
            }
            return (num1, num2)

        case .second, .third:
            // Numbers up to 20
            let num1 = Int.random(in: 1...20)
            let num2 = Int.random(in: 1...20)
            if operation == .subtraction {
                return (max(num1, num2), min(num1, num2))
            } else if operation == .division {
                let divisor = Int.random(in: 2...10)
                return (divisor * Int.random(in: 2...10), divisor)
            }
            return (num1, num2)

        case .fourth, .fifth:
            // Larger numbers up to 50 (or 100 for easy multiplication)
            if operation == .multiplication {
                let num1 = Int.random(in: 2...12)
                let num2 = Int.random(in: 2...12)
                return (num1, num2)
            } else if operation == .division {
                let divisor = Int.random(in: 2...12)
                return (divisor * Int.random(in: 2...12), divisor)
            } else {
                let num1 = Int.random(in: 10...50)
                let num2 = Int.random(in: 10...50)
                if operation == .subtraction {
                    return (max(num1, num2), min(num1, num2))
                }
                return (num1, num2)
            }
        }
    }

    private func extractNumbers(from text: String) -> [Int] {
        let pattern = "\\b\\d+\\b"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let nsString = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsString.length))

        return matches.compactMap { match in
            let numberString = nsString.substring(with: match.range)
            return Int(numberString)
        }
    }

    // MARK: - Frustration Detection

    private func detectFrustration(_ question: String) {
        let questionTopic = extractQuestionTopic(question)

        // Check if asking about same topic repeatedly
        if let lastTopic = lastQuestionTopic, lastTopic == questionTopic {
            sameTopicCount += 1

            if sameTopicCount >= 4 {
                // Student has asked similar questions 4+ times
                let encouragementMessage = ChatMessage(
                    content: "I notice you're working hard on this topic! 💪 You're doing great! Sometimes it helps to take a short break or try a different problem. What would you like to do?",
                    isFromStudent: false
                )
                messages.append(encouragementMessage)
                sameTopicCount = 0 // Reset counter
            }
        } else {
            sameTopicCount = 1
            lastQuestionTopic = questionTopic
        }
    }

    private func extractQuestionTopic(_ question: String) -> String {
        let questionLower = question.lowercased()

        // Identify the topic based on keywords
        if questionLower.contains("add") || questionLower.contains("+") || questionLower.contains("plus") {
            return "addition"
        } else if questionLower.contains("subtract") || questionLower.contains("-") || questionLower.contains("minus") {
            return "subtraction"
        } else if questionLower.contains("multiply") || questionLower.contains("×") || questionLower.contains("times") {
            return "multiplication"
        } else if questionLower.contains("divide") || questionLower.contains("÷") || questionLower.contains("split") {
            return "division"
        } else if questionLower.contains("read") || questionLower.contains("word") {
            return "reading"
        } else if questionLower.contains("write") || questionLower.contains("sentence") {
            return "writing"
        } else if questionLower.contains("plant") || questionLower.contains("grow") || questionLower.contains("animal") {
            return "science"
        } else {
            // Default to subject if no specific topic detected
            return currentSubject.rawValue
        }
    }

    // MARK: - Daily Challenges

    func loadDailyChallenge() {
        // Load streak count
        dailyStreak = UserDefaults.standard.integer(forKey: streakCountKey)

        // Try to load today's challenge
        if let data = UserDefaults.standard.data(forKey: dailyChallengeKey),
           let challenge = try? JSONDecoder().decode(DailyChallenge.self, from: data) {
            // Check if it's today's challenge
            if Calendar.current.isDateInToday(challenge.date) {
                currentDailyChallenge = challenge
                return
            }
        }

        // Generate new challenge for today
        generateDailyChallenge()
    }

    private func generateDailyChallenge() {
        guard let student = currentStudent else { return }

        // Rotate through subjects
        let subjects: [Subject] = [.math, .reading, .science, .writing]
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        let subject = subjects[dayOfYear % subjects.count]

        // Generate grade-appropriate question
        let question = generateChallengeQuestion(for: student.gradeLevel, subject: subject)

        let challenge = DailyChallenge(
            question: question,
            subject: subject,
            gradeLevel: student.gradeLevel
        )

        currentDailyChallenge = challenge
        saveDailyChallenge(challenge)
    }

    private func generateChallengeQuestion(for gradeLevel: GradeLevel, subject: Subject) -> String {
        switch subject {
        case .math:
            let (num1, num2) = generateNumberPair(for: gradeLevel, operation: .addition)
            return "Daily Math Challenge: What is \(num1) + \(num2)?"

        case .reading:
            let words = [
                (word: "happy", definition: "feeling joy"),
                (word: "curious", definition: "wanting to learn"),
                (word: "brave", definition: "having courage")
            ]
            let selected = words.randomElement()!
            return "Daily Reading Challenge: What does '\(selected.word)' mean?"

        case .science:
            let questions = [
                "Why do plants need sunlight?",
                "What do animals need to survive?",
                "How does rain form?"
            ]
            return "Daily Science Challenge: \(questions.randomElement()!)"

        case .writing:
            let prompts = [
                "Write a sentence about your favorite animal",
                "Describe something you see outside",
                "Tell about a fun day"
            ]
            return "Daily Writing Challenge: \(prompts.randomElement()!)"

        case .socialStudies:
            return "Daily Social Studies Challenge: Name one way people help each other in your community."
        }
    }

    func completeDailyChallenge() {
        guard var challenge = currentDailyChallenge, !challenge.isCompleted else { return }

        challenge.isCompleted = true
        challenge.completedAt = Date()

        // Update streak
        updateStreak()

        // Save
        currentDailyChallenge = challenge
        saveDailyChallenge(challenge)

        // Trigger celebration!
        onCelebration?()

        // Show congratulations
        let streakMessage = dailyStreak > 1 ? " You're on a \(dailyStreak)-day streak! 🔥" : ""
        let congratsMessage = ChatMessage(
            content: "Amazing! You completed today's challenge! 🏆\(streakMessage)",
            isFromStudent: false
        )
        messages.append(congratsMessage)
    }

    private func updateStreak() {
        let lastCompletion = UserDefaults.standard.object(forKey: lastCompletionKey) as? Date
        let today = Calendar.current.startOfDay(for: Date())

        if let last = lastCompletion {
            let lastDay = Calendar.current.startOfDay(for: last)
            let daysBetween = Calendar.current.dateComponents([.day], from: lastDay, to: today).day ?? 0

            if daysBetween == 1 {
                // Consecutive day - increment streak
                dailyStreak += 1
            } else if daysBetween > 1 {
                // Streak broken - reset to 1
                dailyStreak = 1
            }
            // If daysBetween == 0, already completed today (shouldn't happen)
        } else {
            // First completion ever
            dailyStreak = 1
        }

        UserDefaults.standard.set(dailyStreak, forKey: streakCountKey)
        UserDefaults.standard.set(Date(), forKey: lastCompletionKey)
    }

    private func saveDailyChallenge(_ challenge: DailyChallenge) {
        if let data = try? JSONEncoder().encode(challenge) {
            UserDefaults.standard.set(data, forKey: dailyChallengeKey)
        }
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
