//
//  ContentView.swift
//  StudyBuddyAI
//
//  Main tab-based interface for the app
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var coordinator = AppCoordinator()

    var body: some View {
        Group {
            if coordinator.isOnboardingComplete {
                MainTabView(coordinator: coordinator)
            } else {
                OnboardingView(coordinator: coordinator)
            }
        }
    }
}

// MARK: - Main Tab View

struct MainTabView: View {
    @Bindable var coordinator: AppCoordinator
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        TabView(selection: $coordinator.selectedTab) {
            HomeView(coordinator: coordinator)
                .tabItem {
                    Label(AppTab.home.title, systemImage: AppTab.home.icon)
                }
                .tag(AppTab.home)

            AIChatView(coordinator: coordinator)
                .tabItem {
                    Label(AppTab.chat.title, systemImage: AppTab.chat.icon)
                }
                .tag(AppTab.chat)

            PhotoScannerView(coordinator: coordinator)
                .tabItem {
                    Label(AppTab.photo.title, systemImage: AppTab.photo.icon)
                }
                .tag(AppTab.photo)

            VoiceConversationView(coordinator: coordinator)
                .tabItem {
                    Label(AppTab.voice.title, systemImage: AppTab.voice.icon)
                }
                .tag(AppTab.voice)

            ProgressView(coordinator: coordinator)
                .tabItem {
                    Label(AppTab.progress.title, systemImage: AppTab.progress.icon)
                }
                .tag(AppTab.progress)
        }
        .tint(.purple)
    }
}

// MARK: - Home View

struct HomeView: View {
    @Bindable var coordinator: AppCoordinator
    @Environment(\.modelContext) private var modelContext
    @Query private var students: [StudentProfile]

    @State private var currentStudent: StudentProfile?
    @State private var recentSessions: [HomeworkSession] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Student Greeting
                    if let student = currentStudent {
                        GreetingCard(student: student)
                    }

                    // Quick Action Buttons
                    QuickActionsView(coordinator: coordinator)

                    // Daily Streak
                    if let student = currentStudent {
                        StreakCard(streakCount: student.dailyStreakCount)
                    }

                    // Recent Sessions
                    RecentSessionsCard(sessions: recentSessions)
                }
                .padding()
            }
            .navigationTitle("StudyBuddy AI")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        coordinator.presentSheet(.parentControls)
                    } label: {
                        Image(systemName: "gear")
                    }
                }
            }
        }
        .onAppear {
            loadStudentData()
        }
    }

    private func loadStudentData() {
        currentStudent = students.first
        coordinator.currentStudent = currentStudent

        if let student = currentStudent {
            let repository = HomeworkSessionRepository(modelContext: modelContext)
            recentSessions = (try? repository.fetchRecent(for: student, limit: 5)) ?? []
        }
    }
}

// MARK: - Greeting Card

struct GreetingCard: View {
    let student: StudentProfile

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: student.avatar)
                .font(.system(size: 60))
                .foregroundStyle(.purple.gradient)

            VStack(alignment: .leading, spacing: 4) {
                Text(greeting)
                    .font(.title2.bold())

                Text("Ready to learn?")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding()
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(.purple.opacity(0.1))
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let timeGreeting = hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening"
        return "\(timeGreeting), \(student.name)!"
    }
}

// MARK: - Quick Actions View

struct QuickActionsView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Start")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                QuickActionButton(
                    title: "Ask Question",
                    icon: "message.fill",
                    color: .blue
                ) {
                    coordinator.switchTab(to: .chat)
                }

                QuickActionButton(
                    title: "Take Photo",
                    icon: "camera.fill",
                    color: .green
                ) {
                    coordinator.switchTab(to: .photo)
                }

                QuickActionButton(
                    title: "Voice Chat",
                    icon: "mic.fill",
                    color: .orange
                ) {
                    coordinator.switchTab(to: .voice)
                }
            }
        }
    }
}

struct QuickActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 50, height: 50)
                    .background {
                        Circle()
                            .fill(color.gradient)
                    }

                Text(title)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Streak Card

struct StreakCard: View {
    let streakCount: Int

    var body: some View {
        HStack {
            Image(systemName: "flame.fill")
                .font(.title)
                .foregroundStyle(.orange.gradient)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(streakCount) Day Streak!")
                    .font(.headline)

                Text("Keep it up!")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding()
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(.orange.opacity(0.1))
        }
    }
}

// MARK: - Recent Sessions Card

struct RecentSessionsCard: View {
    let sessions: [HomeworkSession]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Sessions")
                .font(.headline)

            if sessions.isEmpty {
                Text("No recent sessions")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                ForEach(sessions) { session in
                    SessionRowView(session: session)
                }
            }
        }
        .padding()
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        }
    }
}

struct SessionRowView: View {
    let session: HomeworkSession

    var body: some View {
        HStack {
            Image(systemName: session.subject.iconName)
                .font(.title3)
                .foregroundStyle(subjectColor)
                .frame(width: 40, height: 40)
                .background {
                    Circle()
                        .fill(subjectColor.opacity(0.1))
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(session.subject.rawValue)
                    .font(.subheadline.bold())

                Text(session.startTime.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(session.problemsSolved)")
                    .font(.headline)
                    .foregroundStyle(subjectColor)

                Text("problems")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var subjectColor: Color {
        switch session.subject {
        case .math: return .blue
        case .reading: return .green
        case .science: return .purple
        case .writing: return .orange
        case .socialStudies: return .red
        }
    }
}

// MARK: - Onboarding View (Placeholder)

struct OnboardingView: View {
    @Bindable var coordinator: AppCoordinator
    @Environment(\.modelContext) private var modelContext

    @State private var studentName = ""
    @State private var selectedGrade: GradeLevel = .first
    @State private var currentStep = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                // Logo or mascot
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 100))
                    .foregroundStyle(.purple.gradient)

                Text("Welcome to StudyBuddy AI")
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)

                Text("Your friendly homework helper!")
                    .font(.title3)
                    .foregroundStyle(.secondary)

                Spacer()

                // Student setup
                VStack(spacing: 16) {
                    TextField("Student Name", text: $studentName)
                        .textFieldStyle(.roundedBorder)
                        .padding(.horizontal)

                    Picker("Grade Level", selection: $selectedGrade) {
                        ForEach(GradeLevel.allCases, id: \.self) { grade in
                            Text(grade.displayName).tag(grade)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(.horizontal)
                }

                Button("Get Started") {
                    createStudentAndContinue()
                }
                .buttonStyle(.borderedProminent)
                .disabled(studentName.isEmpty)

                Spacer()
            }
            .padding()
        }
    }

    private func createStudentAndContinue() {
        let student = StudentProfile(
            name: studentName,
            gradeLevel: selectedGrade
        )

        let repository = StudentProfileRepository(modelContext: modelContext)
        try? repository.create(student)

        coordinator.completeOnboarding(with: student)
    }
}

// MARK: - Preview

#Preview {
    ContentView()
        .modelContainer(for: [StudentProfile.self, HomeworkSession.self])
}
