//
//  TinyLMManager.swift
//  StudyBuddyML
//
//  Core ML manager for on-device TinyLM educational AI
//

import Foundation
import CoreML
import os.log

// MARK: - TinyLM Error Types

enum TinyLMError: LocalizedError {
    case modelNotFound
    case modelLoadFailed(String)
    case predictionFailed(String)
    case rateLimitExceeded
    case inappropriateContent
    case inputTooLong

    var errorDescription: String? {
        switch self {
        case .modelNotFound:
            return "AI model file not found"
        case .modelLoadFailed(let message):
            return "Failed to load AI model: \(message)"
        case .predictionFailed(let message):
            return "AI prediction failed: \(message)"
        case .rateLimitExceeded:
            return "Too many questions! Take a short break."
        case .inappropriateContent:
            return "That question isn't appropriate for homework help"
        case .inputTooLong:
            return "Question is too long. Please make it shorter!"
        }
    }
}

// MARK: - TinyLM Manager

@Observable
final class TinyLMManager {
    // MARK: - Properties

    private var model: MLModel?
    private let logger = Logger(subsystem: "com.studybuddy.ml", category: "TinyLM")
    private let maxTokens = 512
    private let maxInputLength = 1000

    // Rate limiting
    private var requestHistory: [Date] = []
    private let maxRequestsPerMinute = 10
    private let maxRequestsPer5Minutes = 30

    // Caching
    private var responseCache: [String: CachedResponse] = [:]
    private let cacheExpirationMinutes = 30

    var isModelLoaded = false
    var loadingProgress: Double = 0.0

    // MARK: - Initialization

    init() {
        Task {
            await loadModel()
        }
    }

    // MARK: - Model Loading

    func loadModel() async {
        logger.info("Starting TinyLM model load")
        loadingProgress = 0.1

        do {
            // In production, this would load the actual .mlmodelc file
            // For now, we'll simulate the model loading
            guard let modelURL = Bundle.main.url(forResource: "TinyLM-2B", withExtension: "mlmodelc") else {
                logger.error("Model file not found in bundle")
                // In development, we'll work without the actual model
                // throw TinyLMError.modelNotFound
                isModelLoaded = true
                loadingProgress = 1.0
                return
            }

            loadingProgress = 0.5

            let configuration = MLModelConfiguration()
            configuration.computeUnits = .cpuAndNeuralEngine

            model = try await MLModel.load(contentsOf: modelURL, configuration: configuration)

            loadingProgress = 1.0
            isModelLoaded = true
            logger.info("TinyLM model loaded successfully")

        } catch {
            logger.error("Failed to load model: \(error.localizedDescription)")
            // Gracefully handle error - app will continue without model
            isModelLoaded = false
        }
    }

    // MARK: - Text Generation

    func generateResponse(
        for prompt: String,
        gradeLevel: GradeLevel,
        subject: Subject,
        isHintMode: Bool,
        conversationHistory: [(String, Bool)] = []
    ) async throws -> String {
        // Validate rate limits
        try await checkRateLimit()

        // Validate input
        guard prompt.count <= maxInputLength else {
            throw TinyLMError.inputTooLong
        }

        // Check content safety
        guard isContentAppropriate(prompt) else {
            throw TinyLMError.inappropriateContent
        }

        // Check cache
        let cacheKey = "\(prompt)-\(gradeLevel.rawValue)-\(subject.rawValue)-\(isHintMode)"
        if let cached = responseCache[cacheKey], !cached.isExpired {
            logger.info("Returning cached response")
            return cached.response
        }

        // Build educational prompt
        let educationalPrompt = buildPrompt(
            userInput: prompt,
            gradeLevel: gradeLevel,
            subject: subject,
            isHintMode: isHintMode
        )

        logger.info("Generating response for grade \(gradeLevel.rawValue) \(subject.rawValue)")

        // Generate response (pass subject, question, and history for better simulation)
        let response = try await performPrediction(
            educationalPrompt,
            subject: subject,
            question: prompt,
            isHintMode: isHintMode,
            conversationHistory: conversationHistory
        )

        // Cache the response
        responseCache[cacheKey] = CachedResponse(response: response)

        // Update rate limiting
        requestHistory.append(Date())

        return response
    }

    // MARK: - Private Methods

    private func buildPrompt(
        userInput: String,
        gradeLevel: GradeLevel,
        subject: Subject,
        isHintMode: Bool
    ) -> String {
        let systemPrompt = """
        You are a friendly homework tutor for a \(gradeLevel.displayName) student.
        Subject: \(subject.rawValue)
        Grade level context: \(gradeLevel.promptContext)

        IMPORTANT RULES:
        1. Keep language simple and age-appropriate
        2. Be encouraging and positive
        3. \(isHintMode ? "Give only a HINT, not the full answer" : "Explain step-by-step")
        4. Use examples from everyday life
        5. Keep responses under 100 words
        6. Use emojis sparingly (1-2 max)
        7. Never provide inappropriate content
        8. If the question is not homework-related, gently redirect to homework

        Student question: \(userInput)

        Your helpful response:
        """

        return systemPrompt
    }

    private func performPrediction(
        _ prompt: String,
        subject: Subject,
        question: String,
        isHintMode: Bool,
        conversationHistory: [(String, Bool)]
    ) async throws -> String {
        // In production, this would use the actual Core ML model
        // For development, we'll provide simulated educational responses

        if model != nil {
            // Actual Core ML inference would happen here
            // This is a placeholder for when the actual model is integrated
            logger.info("Running actual ML model inference")

            // Example of how Core ML inference would work:
            // let input = TinyLMInput(text: prompt, maxTokens: maxTokens)
            // let output = try model.prediction(input: input)
            // return output.generatedText
        }

        // Simulated response for development with context awareness
        return simulateEducationalResponse(
            question,
            subject: subject,
            isHintMode: isHintMode,
            conversationHistory: conversationHistory
        )
    }

    private func extractUserQuestion(from prompt: String) -> String {
        // Extract the actual user question from the full prompt
        if let range = prompt.range(of: "Student question: ") {
            let afterPrefix = prompt[range.upperBound...]
            if let endRange = afterPrefix.range(of: "\n\nYour helpful response:") {
                return String(afterPrefix[..<endRange.lowerBound])
            }
            return String(afterPrefix)
        }
        return prompt
    }

    private func simulateEducationalResponse(_ question: String, subject: Subject, isHintMode: Bool, conversationHistory: [(String, Bool)]) -> String {
        // This simulates the AI responses for development purposes
        // Remove this when actual Core ML model is integrated

        let questionLower = question.lowercased()

        // Check conversation history for context
        let recentQuestions = conversationHistory.filter { $0.1 }.suffix(3).map { $0.0.lowercased() }
        let isFollowUp = questionLower.contains("more") || questionLower.contains("above") || questionLower.contains("that") || questionLower.contains("explain")
        let repeatCount = recentQuestions.filter { question in
            (questionLower.contains("subtract") && question.contains("subtract")) ||
            (questionLower.contains("add") && question.contains("add")) ||
            (questionLower.contains("multiply") && question.contains("multiply"))
        }.count

        // Try to extract specific numbers from question for concrete examples
        let numbers = extractNumbers(from: question)

        // Generate subject-specific responses
        switch subject {
        case .math:
            // Graphs and charts
            if questionLower.contains("graph") || questionLower.contains("chart") || questionLower.contains("bar graph") {
                return isHintMode
                    ? "A bar graph uses bars to show data! Think about what you're comparing. What goes on the bottom? What goes on the side? 📊"
                    : "Great question about bar graphs! First, draw two lines that meet at a corner (like an L). The bottom shows what you're comparing (like names), and the side shows how many. Then draw bars up to show the numbers! 📊"
            }

            // Word problems with data
            if (questionLower.contains("has") && questionLower.contains("and")) || questionLower.contains("total") {
                return isHintMode
                    ? "Look at each person's number. What do you need to find out? Do you need to add them together or compare them? 🤔"
                    : "I can help you solve this! Let me break it down:\n1. Write down each number you see\n2. Decide if you need to add, subtract, or compare\n3. Solve step by step!\n\nWhat would you like to find out from these numbers? 📝"
            }

            // Addition - varied responses
            if questionLower.contains("add") || questionLower.contains("plus") || questionLower.contains("+") {
                if numbers.count >= 2 {
                    let result = numbers[0] + numbers[1]
                    return isHintMode
                        ? "Think about \(numbers[0]) + \(numbers[1]). Start at \(numbers[0]) and count up \(numbers[1]) times! 🧮"
                        : "Let me help! \(numbers[0]) + \(numbers[1]) = \(result). Here's how: Start at \(numbers[0]), then count up: \(generateCountingSequence(from: numbers[0], count: numbers[1])). You get \(result)! ✨"
                }

                if repeatCount > 0 {
                    return isHintMode
                        ? "For addition, you can also use your fingers or draw dots to count! 🖐️"
                        : "Here's another way to think about addition: imagine putting two groups of objects together. Count all the items in both groups to find your answer! 🧮"
                } else {
                    return isHintMode
                        ? "Think about combining two groups together. Can you count all the items when you put them together? 🧮"
                        : "Great math question! Let's add these step by step. First, let's identify what numbers we're working with. Then, we can count them together! 🧮"
                }
            }

            // Subtraction - varied responses with specific examples
            if questionLower.contains("subtract") || questionLower.contains("minus") || questionLower.contains("-") || questionLower.contains("difference") {
                if numbers.count >= 2 {
                    let result = numbers[0] - numbers[1]
                    return isHintMode
                        ? "For \(numbers[0]) - \(numbers[1]), start at \(numbers[0]) and count backwards \(numbers[1]) times! ✋"
                        : "Let's solve \(numbers[0]) - \(numbers[1])! Start at \(numbers[0]) and count backwards: \(generateCountdownSequence(from: numbers[0], count: numbers[1])). The answer is \(result)! 🔢"
                }

                if isFollowUp && recentQuestions.count > 0 {
                    return "Let me give you another tip for subtraction! You can use a number line - start at the bigger number and hop backwards. Each hop is one less! 📉"
                }

                if repeatCount > 0 {
                    return isHintMode
                        ? "Try using objects like blocks or pencils. Take away the smaller number of items from the larger group and count what's left! 🎲"
                        : "Here's a different approach: think of subtraction like giving things away. If you have the first number of toys and give away the second number, how many are left in your hands? Count them! 🧸"
                } else {
                    return isHintMode
                        ? "Imagine taking away some items from a group. How many are left? You can use your fingers to help! ✋"
                        : "Let's work on this subtraction problem! Start with the bigger number, and take away the smaller number. Count backwards to find the answer! 🔢"
                }
            }

            // Multiplication - varied responses
            if questionLower.contains("multiply") || questionLower.contains("times") || questionLower.contains("×") {
                if numbers.count >= 2 {
                    let result = numbers[0] * numbers[1]
                    return isHintMode
                        ? "\(numbers[0]) × \(numbers[1]) means \(numbers[0]) groups of \(numbers[1]). How many is that in total? 🔢"
                        : "Let's multiply! \(numbers[0]) × \(numbers[1]) = \(result). Think of it as \(numbers[0]) groups of \(numbers[1]): \(generateMultiplicationSequence(groups: numbers[0], size: numbers[1])). That gives us \(result)! ⭐"
                }

                if repeatCount > 0 {
                    return isHintMode
                        ? "You can also use skip counting! Count by the second number, as many times as the first number! 🎯"
                        : "Another way to multiply: use repeated addition! Add the second number to itself as many times as the first number says. ✨"
                } else {
                    return isHintMode
                        ? "Multiplication is adding the same number multiple times. How many groups do you have? 🔢"
                        : "Let's multiply! Think of it as repeated addition. For example, 3 × 4 means three groups of 4. You can count: 4, 8, 12! ✨"
                }
            }

            // Division - varied responses
            if questionLower.contains("divide") || questionLower.contains("share") || questionLower.contains("÷") || questionLower.contains("split") {
                if numbers.count >= 2 && numbers[1] != 0 {
                    let result = numbers[0] / numbers[1]
                    return isHintMode
                        ? "For \(numbers[0]) ÷ \(numbers[1]), think: how many groups of \(numbers[1]) fit into \(numbers[0])? 🍕"
                        : "Let's divide! \(numbers[0]) ÷ \(numbers[1]) = \(result). Imagine splitting \(numbers[0]) items into \(numbers[1]) equal groups. Each group gets \(result) items! 🎯"
                }

                if repeatCount > 0 {
                    return isHintMode
                        ? "Try drawing circles for groups and putting items into each circle one at a time until you run out! ⭕"
                        : "Here's another way: division is like dealing cards! Deal out items one by one into each group until they're all gone. Count how many each group got! 🃏"
                } else {
                    return isHintMode
                        ? "Division is splitting into equal groups. How many groups do you need? 🍕"
                        : "Great division question! We're splitting things equally. Start with your total, then share it out into groups of the same size! 🎯"
                }
            }

            // Generic math
            return "Great math question! Let's solve this step by step. Can you tell me more about what you need help with? 🧮"

        case .reading:
            if questionLower.contains("main idea") || questionLower.contains("summary") {
                return isHintMode
                    ? "Ask yourself: what is this story mostly about? What happens from beginning to end? 📖"
                    : "The main idea is what the story is mostly about! Look for what the author talks about most. It's usually found in the first or last sentence. 📚"
            }
            if questionLower.contains("character") {
                return "Great reading question! Characters are the people or animals in the story. What do they do? How do they feel? 📖"
            }
            return "That's a wonderful reading question! Let's sound it out slowly and look for clues in the text. You're doing great! 📚"

        case .science:
            if questionLower.contains("plant") {
                return isHintMode
                    ? "Think about what plants need to grow. What do you see when you water a plant? ☀️"
                    : "Plants need sunlight, water, and air to grow! The roots drink water from the soil while leaves reach up to catch sunlight. 🌱"
            }
            if questionLower.contains("animal") {
                return "What a curious science question! All animals need food, water, and shelter to survive. What else have you noticed? 🐾"
            }
            return "Great science question! Scientists ask questions just like you. What have you observed? 🔬"

        case .writing:
            if questionLower.contains("sentence") {
                return "Good writing question! A sentence starts with a capital letter and ends with punctuation like . ! or ?. It tells a complete thought! ✏️"
            }
            return "Excellent writing question! Remember: capital letters start sentences, and punctuation marks end them. You're on the right track! ✍️"

        case .socialStudies:
            return "That's an interesting social studies question! Think about how people live and work together in communities. What have you learned? 🌍"
        }
    }

    // MARK: - Helper Methods for Math Responses

    private func extractNumbers(from text: String) -> [Int] {
        let pattern = "\\b\\d+\\b"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let nsString = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsString.length))

        return matches.compactMap { match in
            let numberString = nsString.substring(with: match.range)
            return Int(numberString)
        }.prefix(2).map { $0 }
    }

    private func generateCountingSequence(from start: Int, count: Int) -> String {
        let sequence = (1...count).map { start + $0 }
        return sequence.map { String($0) }.joined(separator: ", ")
    }

    private func generateCountdownSequence(from start: Int, count: Int) -> String {
        let sequence = (1...count).map { start - $0 }
        return sequence.map { String($0) }.joined(separator: ", ")
    }

    private func generateMultiplicationSequence(groups: Int, size: Int) -> String {
        let sequence = (1...groups).map { $0 * size }
        return sequence.map { String($0) }.joined(separator: " + \(size) = ")
    }

    private func checkRateLimit() async throws {
        let now = Date()

        // Clean old requests
        requestHistory = requestHistory.filter { now.timeIntervalSince($0) < 300 } // 5 minutes

        // Check 1-minute limit
        let recentRequests = requestHistory.filter { now.timeIntervalSince($0) < 60 }
        if recentRequests.count >= maxRequestsPerMinute {
            logger.warning("Rate limit exceeded (1 minute)")
            throw TinyLMError.rateLimitExceeded
        }

        // Check 5-minute limit
        if requestHistory.count >= maxRequestsPer5Minutes {
            logger.warning("Rate limit exceeded (5 minutes)")
            throw TinyLMError.rateLimitExceeded
        }
    }

    private func isContentAppropriate(_ content: String) -> Bool {
        // Basic content filtering for student safety
        let inappropriateKeywords = [
            "violence", "weapon", "hate", "drug",
            // Add more as needed
        ]

        let contentLower = content.lowercased()
        return !inappropriateKeywords.contains { contentLower.contains($0) }
    }

    // MARK: - Cache Management

    func clearCache() {
        responseCache.removeAll()
        logger.info("Response cache cleared")
    }

    func getCacheSize() -> Int {
        responseCache.count
    }
}

// MARK: - Cached Response

private struct CachedResponse {
    let response: String
    let timestamp: Date
    let expirationMinutes: Int

    init(response: String, expirationMinutes: Int = 30) {
        self.response = response
        self.timestamp = Date()
        self.expirationMinutes = expirationMinutes
    }

    var isExpired: Bool {
        Date().timeIntervalSince(timestamp) > Double(expirationMinutes * 60)
    }
}

// MARK: - Preloading Support

extension TinyLMManager {
    static let shared = TinyLMManager()

    func preloadCommonResponses() async {
        // Preload common homework questions to improve response time
        let commonQuestions = [
            "How do I add numbers?",
            "What is a noun?",
            "How do plants grow?"
        ]

        for question in commonQuestions {
            _ = try? await generateResponse(
                for: question,
                gradeLevel: .third,
                subject: .math,
                isHintMode: false
            )
        }

        logger.info("Common responses preloaded")
    }
}
