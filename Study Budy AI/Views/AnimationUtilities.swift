//
//  AnimationUtilities.swift
//  StudyBuddyAI
//
//  Reusable animations, haptics, and visual effects
//

import SwiftUI
import UIKit

// MARK: - Confetti Animation

struct ConfettiView: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            ForEach(0..<50) { index in
                ConfettiPiece(index: index)
                    .offset(y: animate ? 800 : -100)
                    .opacity(animate ? 0 : 1)
            }
        }
        .onAppear {
            withAnimation(.easeIn(duration: 3)) {
                animate = true
            }
        }
    }
}

struct ConfettiPiece: View {
    let index: Int

    private var randomColor: Color {
        [Color.red, .blue, .green, .yellow, .purple, .orange].randomElement() ?? .blue
    }

    private var randomX: CGFloat {
        CGFloat.random(in: -200...200)
    }

    private var randomRotation: Double {
        Double.random(in: 0...360)
    }

    var body: some View {
        Rectangle()
            .fill(randomColor)
            .frame(width: 10, height: 10)
            .rotationEffect(.degrees(randomRotation))
            .offset(x: randomX)
    }
}

// MARK: - Success Animation

struct SuccessAnimationView: View {
    @State private var scale: CGFloat = 0.5
    @State private var opacity: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .fill(.green.opacity(0.2))
                .scaleEffect(scale)

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green)
                .scaleEffect(scale)
                .opacity(opacity)
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                scale = 1.0
                opacity = 1.0
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                HapticManager.shared.notification(type: .success)
            }
        }
    }
}

// MARK: - Shimmer Effect

struct ShimmerEffect: ViewModifier {
    @State private var phase: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geometry in
                    LinearGradient(
                        colors: [
                            .clear,
                            .white.opacity(0.3),
                            .clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geometry.size.width * 2)
                    .offset(x: -geometry.size.width + phase)
                    .onAppear {
                        withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                            phase = geometry.size.width * 2
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

extension View {
    func shimmer() -> some View {
        modifier(ShimmerEffect())
    }
}

// MARK: - Pulse Animation

struct PulseEffect: ViewModifier {
    @State private var isPulsing = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPulsing ? 1.05 : 1.0)
            .opacity(isPulsing ? 0.8 : 1.0)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }
    }
}

extension View {
    func pulse() -> some View {
        modifier(PulseEffect())
    }
}

// MARK: - Bounce Animation

struct BounceEffect: ViewModifier {
    @State private var isBouncing = false
    let trigger: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(isBouncing ? 1.2 : 1.0)
            .onChange(of: trigger) { _, _ in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    isBouncing = true
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        isBouncing = false
                    }
                }
            }
    }
}

extension View {
    func bounce(trigger: Bool) -> some View {
        modifier(BounceEffect(trigger: trigger))
    }
}

// MARK: - Haptic Manager

final class HapticManager {
    static let shared = HapticManager()

    private init() {}

    func impact(style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }

    func notification(type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(type)
    }

    func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }
}

// MARK: - AR Rewards View (RealityKit Integration)

import RealityKit

struct ARRewardView: View {
    let achievement: Achievement
    @State private var arView = ARView(frame: .zero)
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            // AR View would go here
            // For now, showing a placeholder
            ARViewContainer()
                .edgesIgnoringSafeArea(.all)

            VStack {
                Spacer()

                VStack(spacing: 16) {
                    Text("Achievement Unlocked!")
                        .font(.title.bold())
                        .foregroundStyle(.white)

                    Text(achievement.title)
                        .font(.headline)
                        .foregroundStyle(.white)

                    Button {
                        dismiss()
                    } label: {
                        Text("Awesome!")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .padding()
                            .background(.purple.gradient)
                            .clipShape(Capsule())
                    }
                }
                .padding()
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .padding()
            }
        }
    }
}

struct ARViewContainer: UIViewRepresentable {
    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)

        // Configure AR session
        // In production, this would load the actual AR scene
        // For now, it's a placeholder

        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}
}

// MARK: - Loading Animation

struct LoadingAnimationView: View {
    @State private var isAnimating = false

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(.purple)
                    .frame(width: 12, height: 12)
                    .scaleEffect(isAnimating ? 1 : 0.5)
                    .animation(
                        .easeInOut(duration: 0.6)
                        .repeatForever()
                        .delay(Double(index) * 0.2),
                        value: isAnimating
                    )
            }
        }
        .onAppear {
            isAnimating = true
        }
    }
}

// MARK: - Star Rating Animation

struct StarRatingView: View {
    let rating: Int
    @State private var animatedRating = 0

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...5, id: \.self) { index in
                Image(systemName: index <= animatedRating ? "star.fill" : "star")
                    .font(.title2)
                    .foregroundStyle(.yellow)
                    .scaleEffect(index == animatedRating ? 1.3 : 1.0)
                    .animation(.spring(response: 0.3, dampingFraction: 0.6), value: animatedRating)
            }
        }
        .onAppear {
            animateRating()
        }
    }

    private func animateRating() {
        for index in 1...rating {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.2) {
                animatedRating = index
                HapticManager.shared.impact(style: .light)
            }
        }
    }
}

// MARK: - Progress Bar Animation

struct AnimatedProgressBar: View {
    let progress: Double
    let color: Color

    @State private var animatedProgress: Double = 0

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray6))

                RoundedRectangle(cornerRadius: 8)
                    .fill(color.gradient)
                    .frame(width: geometry.size.width * animatedProgress)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.0)) {
                animatedProgress = progress
            }
        }
    }
}

// MARK: - Slide In Animation

struct SlideInModifier: ViewModifier {
    let edge: Edge
    @State private var offset: CGFloat = 100

    func body(content: Content) -> some View {
        content
            .offset(x: edge == .leading || edge == .trailing ? offset : 0,
                   y: edge == .top || edge == .bottom ? offset : 0)
            .onAppear {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    offset = 0
                }
            }
    }
}

extension View {
    func slideIn(from edge: Edge) -> some View {
        modifier(SlideInModifier(edge: edge))
    }
}
