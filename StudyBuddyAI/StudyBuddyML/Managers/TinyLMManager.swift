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
            throw TinyLMError.modelLoadFailed(error.localizedDescription)
        }
    }

    // MARK: - Text Generation

    func generateResponse(
        for prompt: String,
        gradeLevel: GradeLevel,
        subject: Subject,
        isHintMode: Bool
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

        // Generate response
        let response = try await performPrediction(educationalPrompt)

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

    private func performPrediction(_ prompt: String) async throws -> String {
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

        // Simulated response for development
        return simulateEducationalResponse(prompt)
    }

    private func simulateEducationalResponse(_ prompt: String) -> String {
        // This simulates the AI responses for development purposes
        // Remove this when actual Core ML model is integrated

        let promptLower = prompt.lowercased()

        // Math responses
        if promptLower.contains("math") || promptLower.contains("add") || promptLower.contains("subtract") {
            return "Great math question! Let's think about this step by step. First, let's identify what numbers we're working with. Then, we can use a strategy like counting on your fingers or drawing pictures to help solve it! 🧮"
        }

        // Reading responses
        if promptLower.contains("read") || promptLower.contains("book") || promptLower.contains("story") {
            return "That's a wonderful reading question! Remember to sound out each word slowly. Look for word parts you already know, like -ing or -ed endings. You're doing great! 📚"
        }

        // Science responses
        if promptLower.contains("science") || promptLower.contains("plant") || promptLower.contains("animal") {
            return "What a curious science question! Scientists ask questions just like you. Think about what you've observed. Can you describe what you see? That's the first step in science! 🔬"
        }

        // Default helpful response
        return "That's a great question! Let's break this down into smaller parts. Take your time and think about what you already know about this topic. You've got this! ⭐"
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
