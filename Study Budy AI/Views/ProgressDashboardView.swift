//
//  ProgressDashboardView.swift
//  StudyBuddyAI
//
//  Progress tracking dashboard and parent controls
//

import SwiftUI
import SwiftData
import Charts

// MARK: - Progress View (Main Tab)

struct ProgressTabView: View {
    @Bindable var coordinator: AppCoordinator
    @Environment(\.modelContext) private var modelContext
    @Query private var students: [StudentProfile]

    @State private var statistics: ProgressStatistics = .empty
    @State private var selectedTimeRange: TimeRange = .week

    enum TimeRange: String, CaseIterable {
        case week = "Week"
        case month = "Month"
        case all = "All Time"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Time range selector
                    Picker("Time Range", selection: $selectedTimeRange) {
                        ForEach(TimeRange.allCases, id: \.self) { range in
                            Text(range.rawValue).tag(range)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    // Summary stats
                    StatsSummaryView(statistics: statistics)

                    // Subject breakdown
                    SubjectBreakdownView(subjectData: statistics.subjectBreakdown)

                    // Activity chart
                    ActivityChartView(weeklyActivity: statistics.weeklyActivity)

                    // Achievements
                    if let student = students.first {
                        AchievementsGridView(achievements: student.achievements ?? [])
                    }
                }
                .padding()
            }
            .navigationTitle("Progress")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        coordinator.presentSheet(.parentControls)
                    } label: {
                        Image(systemName: "lock.shield")
                    }
                }
            }
            .onAppear {
                loadStatistics()
            }
        }
    }

    private func loadStatistics() {
        guard let student = students.first else { return }

        let repository = HomeworkSessionRepository(modelContext: modelContext)
        statistics = (try? repository.getStatistics(for: student)) ?? .empty
    }
}

// MARK: - Stats Summary View

struct StatsSummaryView: View {
    let statistics: ProgressStatistics

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                StatCard(
                    title: "Total Sessions",
                    value: "\(statistics.totalSessions)",
                    icon: "book.fill",
                    color: .blue
                )

                StatCard(
                    title: "Time Spent",
                    value: "\(statistics.totalTimeMinutes / 60)h",
                    icon: "clock.fill",
                    color: .green
                )
            }

            HStack(spacing: 16) {
                StatCard(
                    title: "Problems Solved",
                    value: "\(statistics.problemsSolved)",
                    icon: "checkmark.circle.fill",
                    color: .purple
                )

                StatCard(
                    title: "Current Streak",
                    value: "\(statistics.currentStreak)",
                    icon: "flame.fill",
                    color: .orange
                )
            }
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title)
                .foregroundStyle(color.gradient)

            Text(value)
                .font(.title.bold())

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(color.opacity(0.1))
        }
    }
}

// MARK: - Subject Breakdown View

struct SubjectBreakdownView: View {
    let subjectData: [Subject: Int]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Subject Breakdown")
                .font(.headline)
                .padding(.horizontal)

            if subjectData.isEmpty {
                Text("No data available")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding()
            } else {
                ForEach(Array(subjectData.keys.sorted(by: { subjectData[$0]! > subjectData[$1]! })), id: \.self) { subject in
                    SubjectProgressBar(
                        subject: subject,
                        count: subjectData[subject] ?? 0,
                        total: subjectData.values.reduce(0, +)
                    )
                }
                .padding(.horizontal)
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

struct SubjectProgressBar: View {
    let subject: Subject
    let count: Int
    let total: Int

    var percentage: Double {
        total > 0 ? Double(count) / Double(total) : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: subject.iconName)
                    .font(.caption)
                    .foregroundStyle(subjectColor)

                Text(subject.rawValue)
                    .font(.subheadline.bold())

                Spacer()

                Text("\(count) sessions")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text("\(Int(percentage * 100))%")
                    .font(.caption.bold())
                    .foregroundStyle(subjectColor)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(.systemGray6))
                        .frame(height: 8)

                    RoundedRectangle(cornerRadius: 4)
                        .fill(subjectColor.gradient)
                        .frame(width: geometry.size.width * percentage, height: 8)
                }
            }
            .frame(height: 8)
        }
    }

    private var subjectColor: Color {
        switch subject {
        case .math: return .blue
        case .reading: return .green
        case .science: return .purple
        case .writing: return .orange
        case .socialStudies: return .red
        }
    }
}

// MARK: - Activity Chart View

struct ActivityChartView: View {
    let weeklyActivity: [Date: Int]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Weekly Activity")
                .font(.headline)

            if weeklyActivity.isEmpty {
                Text("No activity data")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding()
            } else {
                Chart {
                    ForEach(sortedActivityData, id: \.date) { item in
                        BarMark(
                            x: .value("Day", item.date, unit: .day),
                            y: .value("Sessions", item.count)
                        )
                        .foregroundStyle(.purple.gradient)
                    }
                }
                .frame(height: 150)
            }
        }
        .padding()
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        }
    }

    private var sortedActivityData: [(date: Date, count: Int)] {
        weeklyActivity
            .map { (date: $0.key, count: $0.value) }
            .sorted { $0.date < $1.date }
    }
}

// MARK: - Achievements Grid View

struct AchievementsGridView: View {
    let achievements: [Achievement]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Achievements")
                .font(.headline)

            if achievements.isEmpty {
                Text("No achievements yet. Keep studying!")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding()
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 16) {
                    ForEach(achievements) { achievement in
                        AchievementBadgeView(achievement: achievement)
                    }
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

struct AchievementBadgeView: View {
    let achievement: Achievement

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: achievement.iconName)
                .font(.title)
                .foregroundStyle(.yellow.gradient)
                .frame(width: 60, height: 60)
                .background {
                    Circle()
                        .fill(.yellow.opacity(0.1))
                }

            Text(achievement.title)
                .font(.caption2.bold())
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Parent Controls View

struct ParentControlsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var students: [StudentProfile]

    @State private var sessionTimeLimit: Double = 20
    @State private var dyslexiaMode = false
    @State private var voiceEnabled = true
    @State private var selectedSubjects: Set<Subject> = []
    @State private var showingExportSheet = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Session Settings") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Time Limit")
                            Spacer()
                            Text("\(Int(sessionTimeLimit)) minutes")
                                .foregroundStyle(.secondary)
                        }

                        Slider(value: $sessionTimeLimit, in: 5...60, step: 5)
                            .tint(.purple)
                    }

                    Toggle("Voice Features", isOn: $voiceEnabled)
                }

                Section("Accessibility") {
                    Toggle("Dyslexia-Friendly Mode", isOn: $dyslexiaMode)

                    if dyslexiaMode {
                        Text("Uses OpenDyslexic font and adjusted spacing")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Subject Focus") {
                    ForEach(Subject.allCases, id: \.self) { subject in
                        Toggle(subject.rawValue, isOn: Binding(
                            get: { selectedSubjects.contains(subject) },
                            set: { isOn in
                                if isOn {
                                    selectedSubjects.insert(subject)
                                } else {
                                    selectedSubjects.remove(subject)
                                }
                            }
                        ))
                    }
                }

                Section("Reports") {
                    Button {
                        showingExportSheet = true
                    } label: {
                        Label("Export Progress Report", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        // Share weekly summary
                    } label: {
                        Label("Share Weekly Summary", systemImage: "square.and.arrow.up.on.square")
                    }
                }

                Section("Content Filtering") {
                    Toggle("Strict Content Filter", isOn: .constant(true))

                    Text("AI responses are filtered for age-appropriate content")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Parent Controls")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveSettings()
                        dismiss()
                    }
                }
            }
            .onAppear {
                loadSettings()
            }
        }
    }

    private func loadSettings() {
        guard let student = students.first else { return }

        sessionTimeLimit = Double(student.sessionTimeLimit)
        dyslexiaMode = student.dyslexiaMode
        voiceEnabled = student.voiceEnabled
        selectedSubjects = Set(student.preferredSubjects)
    }

    private func saveSettings() {
        guard let student = students.first else { return }

        student.sessionTimeLimit = Int(sessionTimeLimit)
        student.dyslexiaMode = dyslexiaMode
        student.voiceEnabled = voiceEnabled
        student.preferredSubjects = Array(selectedSubjects)

        try? modelContext.save()
    }
}

// MARK: - Preview

#Preview("Progress") {
    ProgressTabView(coordinator: AppCoordinator())
        .modelContainer(for: [StudentProfile.self, HomeworkSession.self])
}

#Preview("Parent Controls") {
    ParentControlsView()
        .modelContainer(for: [StudentProfile.self])
}
