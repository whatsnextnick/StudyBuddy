//
//  Study_Budy_AIApp.swift
//  Study Budy AI
//
//  Main app entry point with SwiftData configuration
//

import SwiftUI
import SwiftData

@main
struct Study_Budy_AIApp: App {
    // MARK: - SwiftData Model Container

    let modelContainer: ModelContainer

    init() {
        do {
            // Configure the model container with all models
            let schema = Schema([
                StudentProfile.self,
                HomeworkSession.self,
                QuestionHistory.self,
                VoiceRecording.self,
                PhotoAnnotation.self,
                Achievement.self
            ])

            let modelConfiguration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .none // Change to .automatic for CloudKit sync
            )

            modelContainer = try ModelContainer(
                for: schema,
                configurations: [modelConfiguration]
            )

            // Preload AI model in background
            Task.detached {
                await TinyLMManager.shared.loadModel()
            }

        } catch {
            fatalError("Could not initialize ModelContainer: \(error)")
        }
    }

    // MARK: - App Scene

    var body: some Scene {
        WindowGroup {
            ContentView()
                .modelContainer(modelContainer)
                .preferredColorScheme(nil) // Supports both light and dark mode
                .onAppear {
                    setupAppearance()
                }
        }
    }

    // MARK: - App Appearance Setup

    private func setupAppearance() {
        // Configure navigation bar appearance
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = .systemBackground

        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance

        // Configure tab bar appearance
        let tabBarAppearance = UITabBarAppearance()
        tabBarAppearance.configureWithOpaqueBackground()

        UITabBar.appearance().standardAppearance = tabBarAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabBarAppearance
    }
}

// MARK: - App Configuration

extension Study_Budy_AIApp {
    static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    static var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    static var appName: String {
        Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String ?? "StudyBuddy AI"
    }
}
