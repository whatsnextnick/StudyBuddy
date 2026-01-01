//
//  DataRepository.swift
//  StudyBuddyCore
//
//  Repository pattern implementation for SwiftData persistence
//

import Foundation
import SwiftData
import os.log

// MARK: - Repository Error

enum RepositoryError: LocalizedError {
    case saveFailed(String)
    case fetchFailed(String)
    case deleteFailed(String)
    case notFound

    var errorDescription: String? {
        switch self {
        case .saveFailed(let message):
            return "Save failed: \(message)"
        case .fetchFailed(let message):
            return "Fetch failed: \(message)"
        case .deleteFailed(let message):
            return "Delete failed: \(message)"
        case .notFound:
            return "Item not found"
        }
    }
}

// MARK: - Student Profile Repository

@MainActor
final class StudentProfileRepository {
    private let modelContext: ModelContext
    private let logger = Logger(subsystem: "com.studybuddy.data", category: "StudentProfile")

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - CRUD Operations

    func create(_ profile: StudentProfile) throws {
        modelContext.insert(profile)
        try saveContext()
        logger.info("Student profile created: \(profile.name)")
    }

    func fetch(id: UUID) throws -> StudentProfile? {
        let predicate = #Predicate<StudentProfile> { $0.id == id }
        let descriptor = FetchDescriptor(predicate: predicate)

        do {
            let results = try modelContext.fetch(descriptor)
            return results.first
        } catch {
            throw RepositoryError.fetchFailed(error.localizedDescription)
        }
    }

    func fetchAll() throws -> [StudentProfile] {
        let descriptor = FetchDescriptor<StudentProfile>(
            sortBy: [SortDescriptor(\.name)]
        )

        do {
            return try modelContext.fetch(descriptor)
        } catch {
            throw RepositoryError.fetchFailed(error.localizedDescription)
        }
    }

    func update(_ profile: StudentProfile) throws {
        try saveContext()
        logger.info("Student profile updated: \(profile.name)")
    }

    func delete(_ profile: StudentProfile) throws {
        modelContext.delete(profile)
        try saveContext()
        logger.info("Student profile deleted: \(profile.name)")
    }

    // MARK: - Specific Queries

    func updateDailyStreak(for profile: StudentProfile) throws {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        if let lastActive = profile.lastActiveDate {
            let lastActiveDay = calendar.startOfDay(for: lastActive)
            let daysDifference = calendar.dateComponents([.day], from: lastActiveDay, to: today).day ?? 0

            if daysDifference == 1 {
                // Consecutive day - increment streak
                profile.dailyStreakCount += 1
            } else if daysDifference > 1 {
                // Streak broken - reset
                profile.dailyStreakCount = 1
            }
            // Same day - no change
        } else {
            // First activity
            profile.dailyStreakCount = 1
        }

        profile.lastActiveDate = Date()
        try update(profile)
    }

    private func saveContext() throws {
        do {
            try modelContext.save()
        } catch {
            logger.error("Failed to save context: \(error.localizedDescription)")
            throw RepositoryError.saveFailed(error.localizedDescription)
        }
    }
}

// MARK: - Homework Session Repository

@MainActor
final class HomeworkSessionRepository {
    private let modelContext: ModelContext
    private let logger = Logger(subsystem: "com.studybuddy.data", category: "HomeworkSession")

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - CRUD Operations

    func create(_ session: HomeworkSession, for student: StudentProfile) throws {
        session.student = student
        modelContext.insert(session)
        try saveContext()
        logger.info("Homework session created for \(student.name)")
    }

    func fetch(id: UUID) throws -> HomeworkSession? {
        let predicate = #Predicate<HomeworkSession> { $0.id == id }
        let descriptor = FetchDescriptor(predicate: predicate)

        do {
            let results = try modelContext.fetch(descriptor)
            return results.first
        } catch {
            throw RepositoryError.fetchFailed(error.localizedDescription)
        }
    }

    func fetchRecent(for student: StudentProfile, limit: Int = 10) throws -> [HomeworkSession] {
        let studentId = student.id
        let predicate = #Predicate<HomeworkSession> { session in
            session.student?.id == studentId
        }

        let descriptor = FetchDescriptor(
            predicate: predicate,
            sortBy: [SortDescriptor(\.startTime, order: .reverse)]
        )

        do {
            let results = try modelContext.fetch(descriptor)
            return Array(results.prefix(limit))
        } catch {
            throw RepositoryError.fetchFailed(error.localizedDescription)
        }
    }

    func fetchBySubject(_ subject: Subject, for student: StudentProfile) throws -> [HomeworkSession] {
        let studentId = student.id
        let predicate = #Predicate<HomeworkSession> { session in
            session.student?.id == studentId && session.subject == subject
        }

        let descriptor = FetchDescriptor(
            predicate: predicate,
            sortBy: [SortDescriptor(\.startTime, order: .reverse)]
        )

        do {
            return try modelContext.fetch(descriptor)
        } catch {
            throw RepositoryError.fetchFailed(error.localizedDescription)
        }
    }

    func update(_ session: HomeworkSession) throws {
        try saveContext()
        logger.info("Homework session updated")
    }

    func endSession(_ session: HomeworkSession) throws {
        session.endTime = Date()
        session.durationMinutes = Int(Date().timeIntervalSince(session.startTime) / 60)
        try update(session)
        logger.info("Homework session ended. Duration: \(session.durationMinutes) minutes")
    }

    func delete(_ session: HomeworkSession) throws {
        modelContext.delete(session)
        try saveContext()
        logger.info("Homework session deleted")
    }

    // MARK: - Statistics

    func getStatistics(for student: StudentProfile) throws -> ProgressStatistics {
        let sessions = try fetchAll(for: student)

        let totalSessions = sessions.count
        let totalTimeMinutes = sessions.reduce(0) { $0 + $1.durationMinutes }
        let problemsSolved = sessions.reduce(0) { $0 + $1.problemsSolved }

        var subjectBreakdown: [Subject: Int] = [:]
        for session in sessions {
            subjectBreakdown[session.subject, default: 0] += 1
        }

        var weeklyActivity: [Date: Int] = [:]
        let calendar = Calendar.current
        for session in sessions {
            let day = calendar.startOfDay(for: session.startTime)
            weeklyActivity[day, default: 0] += 1
        }

        return ProgressStatistics(
            totalSessions: totalSessions,
            totalTimeMinutes: totalTimeMinutes,
            problemsSolved: problemsSolved,
            subjectBreakdown: subjectBreakdown,
            weeklyActivity: weeklyActivity,
            currentStreak: student.dailyStreakCount,
            achievements: student.achievements?.count ?? 0
        )
    }

    private func fetchAll(for student: StudentProfile) throws -> [HomeworkSession] {
        let studentId = student.id
        let predicate = #Predicate<HomeworkSession> { session in
            session.student?.id == studentId
        }

        let descriptor = FetchDescriptor(predicate: predicate)

        do {
            return try modelContext.fetch(descriptor)
        } catch {
            throw RepositoryError.fetchFailed(error.localizedDescription)
        }
    }

    private func saveContext() throws {
        do {
            try modelContext.save()
        } catch {
            logger.error("Failed to save context: \(error.localizedDescription)")
            throw RepositoryError.saveFailed(error.localizedDescription)
        }
    }
}

// MARK: - Question History Repository

@MainActor
final class QuestionHistoryRepository {
    private let modelContext: ModelContext
    private let logger = Logger(subsystem: "com.studybuddy.data", category: "QuestionHistory")

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func create(_ question: QuestionHistory, for session: HomeworkSession) throws {
        question.session = session
        modelContext.insert(question)
        try saveContext()
        logger.info("Question saved to history")
    }

    func fetchForSession(_ session: HomeworkSession) throws -> [QuestionHistory] {
        let sessionId = session.id
        let predicate = #Predicate<QuestionHistory> { question in
            question.session?.id == sessionId
        }

        let descriptor = FetchDescriptor(
            predicate: predicate,
            sortBy: [SortDescriptor(\.timestamp)]
        )

        do {
            return try modelContext.fetch(descriptor)
        } catch {
            throw RepositoryError.fetchFailed(error.localizedDescription)
        }
    }

    func searchQuestions(containing searchText: String, subject: Subject? = nil) throws -> [QuestionHistory] {
        var predicate: Predicate<QuestionHistory>

        if let subject = subject {
            predicate = #Predicate<QuestionHistory> { question in
                question.question.localizedStandardContains(searchText) && question.subject == subject
            }
        } else {
            predicate = #Predicate<QuestionHistory> { question in
                question.question.localizedStandardContains(searchText)
            }
        }

        let descriptor = FetchDescriptor(
            predicate: predicate,
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )

        do {
            return try modelContext.fetch(descriptor)
        } catch {
            throw RepositoryError.fetchFailed(error.localizedDescription)
        }
    }

    private func saveContext() throws {
        do {
            try modelContext.save()
        } catch {
            logger.error("Failed to save context: \(error.localizedDescription)")
            throw RepositoryError.saveFailed(error.localizedDescription)
        }
    }
}

// MARK: - Achievement Repository

@MainActor
final class AchievementRepository {
    private let modelContext: ModelContext
    private let logger = Logger(subsystem: "com.studybuddy.data", category: "Achievement")

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func create(_ achievement: Achievement, for student: StudentProfile) throws {
        achievement.student = student
        modelContext.insert(achievement)
        try saveContext()
        logger.info("Achievement earned: \(achievement.title)")
    }

    func fetchAll(for student: StudentProfile) throws -> [Achievement] {
        let studentId = student.id
        let predicate = #Predicate<Achievement> { achievement in
            achievement.student?.id == studentId
        }

        let descriptor = FetchDescriptor(
            predicate: predicate,
            sortBy: [SortDescriptor(\.earnedDate, order: .reverse)]
        )

        do {
            return try modelContext.fetch(descriptor)
        } catch {
            throw RepositoryError.fetchFailed(error.localizedDescription)
        }
    }

    func checkAndAwardAchievements(for student: StudentProfile, sessionRepository: HomeworkSessionRepository) throws {
        guard let sessions = student.sessions else { return }

        let totalProblems = sessions.reduce(0) { $0 + $1.problemsSolved }

        // Check for problem milestones
        if totalProblems >= 10 {
            try awardIfNotExists(.tenProblems, for: student)
        }
        if totalProblems >= 50 {
            try awardIfNotExists(.fiftyProblems, for: student)
        }
        if totalProblems >= 100 {
            try awardIfNotExists(.hundredProblems, for: student)
        }

        // Check for streak achievements
        if student.dailyStreakCount >= 7 {
            try awardIfNotExists(.streakWeek, for: student)
        }

        // Check for subject mastery (20+ sessions in one subject)
        let mathSessions = sessions.filter { $0.subject == .math }.count
        if mathSessions >= 20 {
            try awardIfNotExists(.mathMaster, for: student)
        }

        let readingSessions = sessions.filter { $0.subject == .reading }.count
        if readingSessions >= 20 {
            try awardIfNotExists(.readingRockstar, for: student)
        }

        let scienceSessions = sessions.filter { $0.subject == .science }.count
        if scienceSessions >= 20 {
            try awardIfNotExists(.scienceExplorer, for: student)
        }
    }

    private func awardIfNotExists(_ badgeType: BadgeType, for student: StudentProfile) throws {
        let existing = try fetchAll(for: student)

        if !existing.contains(where: { $0.badgeType == badgeType }) {
            let achievement = Achievement(
                title: badgeType.rawValue,
                achievementDescription: getDescription(for: badgeType),
                iconName: getIcon(for: badgeType),
                badgeType: badgeType,
                arSceneName: getARScene(for: badgeType)
            )

            try create(achievement, for: student)
        }
    }

    private func getDescription(for badgeType: BadgeType) -> String {
        switch badgeType {
        case .firstQuestion: return "Asked your first question!"
        case .streakWeek: return "Studied for 7 days in a row!"
        case .mathMaster: return "Completed 20 math sessions!"
        case .readingRockstar: return "Completed 20 reading sessions!"
        case .scienceExplorer: return "Completed 20 science sessions!"
        case .tenProblems: return "Solved 10 problems!"
        case .fiftyProblems: return "Solved 50 problems!"
        case .hundredProblems: return "Solved 100 problems!"
        }
    }

    private func getIcon(for badgeType: BadgeType) -> String {
        switch badgeType {
        case .firstQuestion: return "questionmark.circle.fill"
        case .streakWeek: return "flame.fill"
        case .mathMaster: return "function"
        case .readingRockstar: return "book.fill"
        case .scienceExplorer: return "flask.fill"
        case .tenProblems: return "star.fill"
        case .fiftyProblems: return "star.circle.fill"
        case .hundredProblems: return "crown.fill"
        }
    }

    private func getARScene(for badgeType: BadgeType) -> String? {
        switch badgeType {
        case .hundredProblems: return "GoldenTrophy"
        case .streakWeek: return "FireBadge"
        case .mathMaster: return "MathCrown"
        default: return nil
        }
    }

    private func saveContext() throws {
        do {
            try modelContext.save()
        } catch {
            logger.error("Failed to save context: \(error.localizedDescription)")
            throw RepositoryError.saveFailed(error.localizedDescription)
        }
    }
}
