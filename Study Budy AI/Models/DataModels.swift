//
//  DataModels.swift
//  StudyBuddyCore
//
//  SwiftData models for StudyBuddy AI educational app
//

import Foundation
import SwiftData

// MARK: - Student Profile

@Model
final class StudentProfile {
    @Attribute(.unique) var id: UUID
    var name: String
    var gradeLevel: GradeLevel
    var avatar: String // SF Symbol name
    var createdAt: Date
    var preferredSubjects: [Subject]
    var dyslexiaMode: Bool
    var voiceEnabled: Bool
    var sessionTimeLimit: Int // minutes
    var dailyStreakCount: Int
    var lastActiveDate: Date?

    @Relationship(deleteRule: .cascade) var sessions: [HomeworkSession]?
    @Relationship(deleteRule: .cascade) var achievements: [Achievement]?

    init(
        id: UUID = UUID(),
        name: String,
        gradeLevel: GradeLevel,
        avatar: String = "person.circle.fill",
        createdAt: Date = Date(),
        preferredSubjects: [Subject] = [],
        dyslexiaMode: Bool = false,
        voiceEnabled: Bool = true,
        sessionTimeLimit: Int = 20,
        dailyStreakCount: Int = 0,
        lastActiveDate: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.gradeLevel = gradeLevel
        self.avatar = avatar
        self.createdAt = createdAt
        self.preferredSubjects = preferredSubjects
        self.dyslexiaMode = dyslexiaMode
        self.voiceEnabled = voiceEnabled
        self.sessionTimeLimit = sessionTimeLimit
        self.dailyStreakCount = dailyStreakCount
        self.lastActiveDate = lastActiveDate
    }
}

// MARK: - Homework Session

@Model
final class HomeworkSession {
    @Attribute(.unique) var id: UUID
    var subject: Subject
    var startTime: Date
    var endTime: Date?
    var durationMinutes: Int
    var questionsAsked: Int
    var hintsUsed: Int
    var problemsSolved: Int
    var sessionType: SessionType

    @Relationship var questions: [QuestionHistory]?
    @Relationship var photoAnnotations: [PhotoAnnotation]?
    @Relationship var voiceRecordings: [VoiceRecording]?
    @Relationship(inverse: \StudentProfile.sessions) var student: StudentProfile?

    init(
        id: UUID = UUID(),
        subject: Subject,
        startTime: Date = Date(),
        endTime: Date? = nil,
        durationMinutes: Int = 0,
        questionsAsked: Int = 0,
        hintsUsed: Int = 0,
        problemsSolved: Int = 0,
        sessionType: SessionType
    ) {
        self.id = id
        self.subject = subject
        self.startTime = startTime
        self.endTime = endTime
        self.durationMinutes = durationMinutes
        self.questionsAsked = questionsAsked
        self.hintsUsed = hintsUsed
        self.problemsSolved = problemsSolved
        self.sessionType = sessionType
    }
}

// MARK: - Question History

@Model
final class QuestionHistory {
    @Attribute(.unique) var id: UUID
    var question: String
    var answer: String
    var isHint: Bool
    var timestamp: Date
    var subject: Subject
    var wasCorrect: Bool?
    var attemptsCount: Int

    @Relationship(inverse: \HomeworkSession.questions) var session: HomeworkSession?

    init(
        id: UUID = UUID(),
        question: String,
        answer: String,
        isHint: Bool,
        timestamp: Date = Date(),
        subject: Subject,
        wasCorrect: Bool? = nil,
        attemptsCount: Int = 1
    ) {
        self.id = id
        self.question = question
        self.answer = answer
        self.isHint = isHint
        self.timestamp = timestamp
        self.subject = subject
        self.wasCorrect = wasCorrect
        self.attemptsCount = attemptsCount
    }
}

// MARK: - Voice Recording

@Model
final class VoiceRecording {
    @Attribute(.unique) var id: UUID
    var audioFileURL: String
    var transcript: String
    var duration: TimeInterval
    var timestamp: Date
    var aiResponse: String?

    @Relationship(inverse: \HomeworkSession.voiceRecordings) var session: HomeworkSession?

    init(
        id: UUID = UUID(),
        audioFileURL: String,
        transcript: String,
        duration: TimeInterval,
        timestamp: Date = Date(),
        aiResponse: String? = nil
    ) {
        self.id = id
        self.audioFileURL = audioFileURL
        self.transcript = transcript
        self.duration = duration
        self.timestamp = timestamp
        self.aiResponse = aiResponse
    }
}

// MARK: - Photo Annotation

@Model
final class PhotoAnnotation {
    @Attribute(.unique) var id: UUID
    var imageURL: String
    var detectedText: String?
    var annotations: Data? // Serialized drawing data
    var timestamp: Date
    var extractedProblem: String?

    @Relationship(inverse: \HomeworkSession.photoAnnotations) var session: HomeworkSession?

    init(
        id: UUID = UUID(),
        imageURL: String,
        detectedText: String? = nil,
        annotations: Data? = nil,
        timestamp: Date = Date(),
        extractedProblem: String? = nil
    ) {
        self.id = id
        self.imageURL = imageURL
        self.detectedText = detectedText
        self.annotations = annotations
        self.timestamp = timestamp
        self.extractedProblem = extractedProblem
    }
}

// MARK: - Achievement

@Model
final class Achievement {
    @Attribute(.unique) var id: UUID
    var title: String
    var achievementDescription: String
    var iconName: String // SF Symbol
    var earnedDate: Date
    var badgeType: BadgeType
    var arSceneName: String? // RealityKit scene

    @Relationship(inverse: \StudentProfile.achievements) var student: StudentProfile?

    init(
        id: UUID = UUID(),
        title: String,
        achievementDescription: String,
        iconName: String,
        earnedDate: Date = Date(),
        badgeType: BadgeType,
        arSceneName: String? = nil
    ) {
        self.id = id
        self.title = title
        self.achievementDescription = achievementDescription
        self.iconName = iconName
        self.earnedDate = earnedDate
        self.badgeType = badgeType
        self.arSceneName = arSceneName
    }
}

// MARK: - Enumerations

enum GradeLevel: String, Codable, CaseIterable {
    case kindergarten = "K"
    case first = "1"
    case second = "2"
    case third = "3"
    case fourth = "4"
    case fifth = "5"

    var displayName: String {
        switch self {
        case .kindergarten: return "Kindergarten"
        case .first: return "1st Grade"
        case .second: return "2nd Grade"
        case .third: return "3rd Grade"
        case .fourth: return "4th Grade"
        case .fifth: return "5th Grade"
        }
    }

    var promptContext: String {
        switch self {
        case .kindergarten:
            return "Simple words, basic counting, shapes, and colors"
        case .first, .second:
            return "Simple sentences, addition/subtraction, basic reading"
        case .third, .fourth, .fifth:
            return "Paragraphs, multiplication/division, science concepts"
        }
    }
}

enum Subject: String, Codable, CaseIterable {
    case math = "Math"
    case reading = "Reading"
    case science = "Science"
    case writing = "Writing"
    case socialStudies = "Social Studies"

    var iconName: String {
        switch self {
        case .math: return "function"
        case .reading: return "book.fill"
        case .science: return "flask.fill"
        case .writing: return "pencil"
        case .socialStudies: return "globe"
        }
    }

    var color: String {
        switch self {
        case .math: return "blue"
        case .reading: return "green"
        case .science: return "purple"
        case .writing: return "orange"
        case .socialStudies: return "red"
        }
    }
}

enum SessionType: String, Codable {
    case textChat = "Text Chat"
    case voiceConversation = "Voice"
    case photoHomework = "Photo"
    case mixed = "Mixed"
}

enum BadgeType: String, Codable {
    case firstQuestion = "First Question"
    case streakWeek = "Week Streak"
    case mathMaster = "Math Master"
    case readingRockstar = "Reading Rockstar"
    case scienceExplorer = "Science Explorer"
    case tenProblems = "10 Problems"
    case fiftyProblems = "50 Problems"
    case hundredProblems = "100 Problems"
}

// MARK: - Chat Message (View-only model for UI)

struct ChatMessage: Identifiable, Equatable {
    let id: UUID
    let content: String
    let isFromStudent: Bool
    let timestamp: Date
    let isHint: Bool
    let attachmentType: AttachmentType?
    let attachmentURL: String?
    let quickReplies: [QuickReply]?
    let suggestedQuestions: [SuggestedQuestion]?

    enum AttachmentType: String {
        case photo
        case voice
    }

    struct QuickReply: Identifiable, Equatable {
        let id = UUID()
        let text: String
        let emoji: String
        let action: QuickReplyAction

        enum QuickReplyAction: String, Equatable {
            case understood
            case needHelp
            case tryAnother
            case takeBreak
        }
    }

    struct SuggestedQuestion: Identifiable, Equatable {
        let id = UUID()
        let text: String
        let emoji: String
        let subject: Subject
    }

    init(
        id: UUID = UUID(),
        content: String,
        isFromStudent: Bool,
        timestamp: Date = Date(),
        isHint: Bool = false,
        attachmentType: AttachmentType? = nil,
        attachmentURL: String? = nil,
        quickReplies: [QuickReply]? = nil,
        suggestedQuestions: [SuggestedQuestion]? = nil
    ) {
        self.id = id
        self.content = content
        self.isFromStudent = isFromStudent
        self.timestamp = timestamp
        self.isHint = isHint
        self.attachmentType = attachmentType
        self.attachmentURL = attachmentURL
        self.quickReplies = quickReplies
        self.suggestedQuestions = suggestedQuestions
    }
}

// MARK: - Daily Challenge

struct DailyChallenge: Codable {
    let date: Date
    let question: String
    let subject: Subject
    let gradeLevel: GradeLevel
    var isCompleted: Bool
    var completedAt: Date?

    init(date: Date = Date(), question: String, subject: Subject, gradeLevel: GradeLevel) {
        self.date = Calendar.current.startOfDay(for: date)
        self.question = question
        self.subject = subject
        self.gradeLevel = gradeLevel
        self.isCompleted = false
        self.completedAt = nil
    }
}

// MARK: - Progress Statistics (Computed model)

struct ProgressStatistics {
    let totalSessions: Int
    let totalTimeMinutes: Int
    let problemsSolved: Int
    let subjectBreakdown: [Subject: Int]
    let weeklyActivity: [Date: Int]
    let currentStreak: Int
    let achievements: Int

    static var empty: ProgressStatistics {
        ProgressStatistics(
            totalSessions: 0,
            totalTimeMinutes: 0,
            problemsSolved: 0,
            subjectBreakdown: [:],
            weeklyActivity: [:],
            currentStreak: 0,
            achievements: 0
        )
    }
}
