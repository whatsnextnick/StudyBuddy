//
//  ContentView.swift
//  Study Budy AI
//
//  Simplified single-screen interface for kids
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var coordinator = AppCoordinator()

    var body: some View {
        Group {
            if coordinator.isOnboardingComplete {
                MainView(coordinator: coordinator)
            } else {
                OnboardingView(coordinator: coordinator)
            }
        }
    }
}

// MARK: - Main View (Chat-first interface)

struct MainView: View {
    @Bindable var coordinator: AppCoordinator
    @Environment(\.modelContext) private var modelContext
    @Query private var students: [StudentProfile]

    @State private var showingProgress = false

    var body: some View {
        AIChatView(coordinator: coordinator)
            .onAppear {
                loadStudentData()
            }
            .sheet(isPresented: $showingProgress) {
                NavigationStack {
                    ProgressTabView(coordinator: coordinator)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Done") {
                                    showingProgress = false
                                }
                            }
                        }
                }
            }
            .environment(\.showProgressAction, ShowProgressAction {
                showingProgress = true
            })
    }

    private func loadStudentData() {
        let currentStudent = students.first
        coordinator.currentStudent = currentStudent
    }
}

// MARK: - Environment Key for Progress Action

struct ShowProgressAction {
    let action: () -> Void

    func callAsFunction() {
        action()
    }
}

private struct ShowProgressActionKey: EnvironmentKey {
    static let defaultValue = ShowProgressAction { }
}

extension EnvironmentValues {
    var showProgressAction: ShowProgressAction {
        get { self[ShowProgressActionKey.self] }
        set { self[ShowProgressActionKey.self] = newValue }
    }
}

// MARK: - Onboarding View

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

        // Insert student directly into modelContext
        modelContext.insert(student)

        // Save the context
        do {
            try modelContext.save()
        } catch {
            print("Error saving student: \(error)")
        }

        // Complete onboarding
        coordinator.completeOnboarding(with: student)
    }
}

// MARK: - Preview

#Preview {
    ContentView()
        .modelContainer(for: [StudentProfile.self, HomeworkSession.self])
}
