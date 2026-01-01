//
//  AppCoordinator.swift
//  StudyBuddyAI
//
//  Coordinator pattern for navigation management
//

import Foundation
import SwiftUI
import Observation

// MARK: - Navigation Destination

enum AppDestination: Hashable {
    case home
    case chat
    case photoScanner
    case voiceConversation
    case progress
    case parentControls
    case settings
    case onboarding
    case achievementDetail(Achievement)
}

// MARK: - Tab Selection

enum AppTab: Int, CaseIterable {
    case home = 0
    case chat = 1
    case photo = 2
    case voice = 3
    case progress = 4

    var title: String {
        switch self {
        case .home: return "Home"
        case .chat: return "Chat"
        case .photo: return "Photo"
        case .voice: return "Voice"
        case .progress: return "Progress"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .chat: return "message.fill"
        case .photo: return "camera.fill"
        case .voice: return "mic.fill"
        case .progress: return "chart.bar.fill"
        }
    }
}

// MARK: - App Coordinator

@Observable
final class AppCoordinator {
    // MARK: - Properties

    var selectedTab: AppTab = .home
    var navigationPath: [AppDestination] = []
    var showingSheet: AppDestination?
    var showingFullScreenCover: AppDestination?

    var isOnboardingComplete: Bool {
        get {
            UserDefaults.standard.bool(forKey: "onboardingComplete")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "onboardingComplete")
        }
    }

    var currentStudent: StudentProfile?

    // MARK: - Navigation Methods

    func navigate(to destination: AppDestination) {
        navigationPath.append(destination)
    }

    func navigateBack() {
        if !navigationPath.isEmpty {
            navigationPath.removeLast()
        }
    }

    func navigateToRoot() {
        navigationPath.removeAll()
    }

    func presentSheet(_ destination: AppDestination) {
        showingSheet = destination
    }

    func presentFullScreenCover(_ destination: AppDestination) {
        showingFullScreenCover = destination
    }

    func dismissSheet() {
        showingSheet = nil
    }

    func dismissFullScreenCover() {
        showingFullScreenCover = nil
    }

    func switchTab(to tab: AppTab) {
        selectedTab = tab
        navigationPath.removeAll()
    }

    // MARK: - Deeplink Handling

    func handle(deeplink: URL) {
        // Parse deeplink and navigate accordingly
        // studybuddy://chat
        // studybuddy://photo
        // studybuddy://voice

        let path = deeplink.path
        switch path {
        case "/chat":
            switchTab(to: .chat)
        case "/photo":
            switchTab(to: .photo)
        case "/voice":
            switchTab(to: .voice)
        case "/progress":
            switchTab(to: .progress)
        default:
            switchTab(to: .home)
        }
    }

    // MARK: - Session Management

    func startNewSession(type: SessionType) {
        switch type {
        case .textChat:
            switchTab(to: .chat)
        case .voiceConversation:
            switchTab(to: .voice)
        case .photoHomework:
            switchTab(to: .photo)
        case .mixed:
            switchTab(to: .chat)
        }
    }

    // MARK: - Onboarding

    func completeOnboarding(with student: StudentProfile) {
        currentStudent = student
        isOnboardingComplete = true
        switchTab(to: .home)
    }

    func resetOnboarding() {
        isOnboardingComplete = false
        currentStudent = nil
        navigationPath.removeAll()
    }
}

// MARK: - View Builder Extension

extension AppCoordinator {
    @ViewBuilder
    func view(for destination: AppDestination) -> some View {
        switch destination {
        case .home:
            Text("Home View") // Placeholder - will be replaced
        case .chat:
            Text("Chat View") // Placeholder - will be replaced
        case .photoScanner:
            Text("Photo Scanner View") // Placeholder - will be replaced
        case .voiceConversation:
            Text("Voice Conversation View") // Placeholder - will be replaced
        case .progress:
            Text("Progress View") // Placeholder - will be replaced
        case .parentControls:
            Text("Parent Controls View") // Placeholder - will be replaced
        case .settings:
            Text("Settings View") // Placeholder - will be replaced
        case .onboarding:
            Text("Onboarding View") // Placeholder - will be replaced
        case .achievementDetail(let achievement):
            AchievementDetailView(achievement: achievement)
        }
    }
}

// MARK: - Achievement Detail View (Placeholder)

struct AchievementDetailView: View {
    let achievement: Achievement

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: achievement.iconName)
                .font(.system(size: 80))
                .foregroundStyle(.yellow)

            Text(achievement.title)
                .font(.title.bold())

            Text(achievement.description)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Text(achievement.earnedDate.formatted(date: .long, time: .omitted))
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding()
        .navigationTitle("Achievement")
    }
}
