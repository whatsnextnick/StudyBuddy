//
//  PhotoScannerView.swift
//  StudyBuddyAI
//
//  Photo homework scanner with Vision text detection and drawing tools
//

import SwiftUI
import PhotosUI
import UIKit

struct PhotoScannerView: View {
    @Bindable var coordinator: AppCoordinator

    @State private var photoHelper = HomeworkPhotoHelper()
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var capturedImage: UIImage?
    @State private var detectedText: DetectedTextResult?
    @State private var isProcessing = false
    @State private var showingCamera = false
    @State private var showingDrawingTools = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let image = capturedImage {
                    // Image preview with detected text overlay
                    ImagePreviewView(
                        image: image,
                        detectedText: detectedText,
                        isProcessing: isProcessing
                    )

                    // Action buttons
                    ActionButtonsView(
                        detectedText: detectedText,
                        onEnhance: { enhanceImage() },
                        onDraw: { showingDrawingTools = true },
                        onAskAI: { askAIAboutImage() },
                        onShare: { shareImage() },
                        onRetake: { retakePhoto() }
                    )
                    .padding()

                } else {
                    // Empty state - choose photo source
                    PhotoSourceSelectionView(
                        onCameraSelected: { showingCamera = true },
                        onLibrarySelected: { }
                    )
                }
            }
            .navigationTitle("Photo Scanner")
            .photosPicker(
                isPresented: Binding(
                    get: { selectedPhotoItem != nil },
                    set: { if !$0 { selectedPhotoItem = nil } }
                ),
                selection: $selectedPhotoItem,
                matching: .images
            )
            .fullScreenCover(isPresented: $showingCamera) {
                CameraView { image in
                    capturedImage = image
                    processImage(image)
                }
            }
            .sheet(isPresented: $showingDrawingTools) {
                if let image = capturedImage {
                    DrawingToolsView(image: image, detectedText: detectedText)
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                Task {
                    await loadPhoto(newItem)
                }
            }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK") { errorMessage = nil }
            } message: {
                if let error = errorMessage {
                    Text(error)
                }
            }
        }
    }

    // MARK: - Image Processing

    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item = item,
              let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { return }

        capturedImage = image
        processImage(image)
    }

    private func processImage(_ image: UIImage) {
        isProcessing = true

        Task {
            do {
                let result = try await photoHelper.recognizeText(in: image)
                detectedText = result
                isProcessing = false
            } catch {
                errorMessage = error.localizedDescription
                isProcessing = false
            }
        }
    }

    private func enhanceImage() {
        guard let image = capturedImage else { return }

        isProcessing = true

        Task {
            let enhanced = await photoHelper.enhanceImage(image)
            capturedImage = enhanced
            isProcessing = false
        }
    }

    private func askAIAboutImage() {
        guard let text = detectedText?.fullText else { return }

        // Switch to chat tab and populate message
        coordinator.switchTab(to: .chat)

        // Note: In a real app, you'd pass this through the coordinator
        // For now, we'll rely on the chat view to handle it
    }

    private func shareImage() {
        guard let image = capturedImage else { return }

        let activityVC = UIActivityViewController(
            activityItems: [image],
            applicationActivities: nil
        )

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first?.rootViewController {
            rootVC.present(activityVC, animated: true)
        }
    }

    private func retakePhoto() {
        capturedImage = nil
        detectedText = nil
        showingCamera = true
    }
}

// MARK: - Photo Source Selection View

struct PhotoSourceSelectionView: View {
    let onCameraSelected: () -> Void
    let onLibrarySelected: () -> Void

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            Image(systemName: "camera.viewfinder")
                .font(.system(size: 80))
                .foregroundStyle(.purple.gradient)

            Text("Scan Your Homework")
                .font(.title.bold())

            Text("Take a photo or choose from your library")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 16) {
                Button {
                    onCameraSelected()
                } label: {
                    Label("Take Photo", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.purple)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                PhotosPicker(selection: Binding<PhotosPickerItem?>(
                    get: { nil },
                    set: { _ in onLibrarySelected() }
                ), matching: .images) {
                    Label("Choose from Library", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.systemGray6))
                        .foregroundStyle(.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(.horizontal)

            Spacer()
        }
        .padding()
    }
}

// MARK: - Image Preview View

struct ImagePreviewView: View {
    let image: UIImage
    let detectedText: DetectedTextResult?
    let isProcessing: Bool

    var body: some View {
        ZStack {
            // Image
            Image(uiImage: image)
                .resizable()
                .scaledToFit()

            // Processing overlay
            if isProcessing {
                Color.black.opacity(0.3)

                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.5)
            }

            // Detected text overlay
            if let result = detectedText, !isProcessing {
                VStack {
                    Spacer()

                    DetectedTextOverlay(result: result)
                }
            }
        }
    }
}

// MARK: - Detected Text Overlay

struct DetectedTextOverlay: View {
    let result: DetectedTextResult

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: result.containsMath ? "function" : "book.fill")
                    .font(.caption)

                Text(result.containsMath ? "Math Problem Detected" : "Text Detected")
                    .font(.caption.bold())

                Spacer()

                Text("\(Int(result.confidence * 100))% confidence")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if !result.detectedProblems.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(result.detectedProblems, id: \.self) { problem in
                        Text(problem)
                            .font(.subheadline)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.yellow.opacity(0.3))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding()
    }
}

// MARK: - Action Buttons View

struct ActionButtonsView: View {
    let detectedText: DetectedTextResult?
    let onEnhance: () -> Void
    let onDraw: () -> Void
    let onAskAI: () -> Void
    let onShare: () -> Void
    let onRetake: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ActionButton(
                    title: "Enhance",
                    icon: "wand.and.stars",
                    color: .purple,
                    action: onEnhance
                )

                ActionButton(
                    title: "Draw",
                    icon: "pencil.tip",
                    color: .orange,
                    action: onDraw
                )

                ActionButton(
                    title: "Share",
                    icon: "square.and.arrow.up",
                    color: .blue,
                    action: onShare
                )
            }

            if detectedText != nil {
                Button {
                    onAskAI()
                } label: {
                    Label("Ask AI About This", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.green.gradient)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }

            Button {
                onRetake()
            } label: {
                Label("Retake Photo", systemImage: "camera.rotate")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.systemGray6))
                    .foregroundStyle(.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }
}

struct ActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)

                Text(title)
                    .font(.caption)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(color.opacity(0.1))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}

// MARK: - Camera View (UIKit Wrapper)

struct CameraView: UIViewControllerRepresentable {
    let onImageCaptured: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraView

        init(_ parent: CameraView) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImageCaptured(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - Drawing Tools View

struct DrawingToolsView: View {
    let image: UIImage
    let detectedText: DetectedTextResult?

    @Environment(\.dismiss) private var dismiss
    @State private var currentDrawing: [DrawingAnnotation] = []
    @State private var selectedTool: DrawingTool = .pen(color: .red, width: 3)

    var body: some View {
        NavigationStack {
            VStack {
                // Canvas
                ZStack {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()

                    // Drawing overlay would go here
                    // For a complete implementation, you'd use Canvas or a custom view
                    DrawingCanvasView(annotations: $currentDrawing, tool: selectedTool)
                }

                // Tool selector
                DrawingToolbar(selectedTool: $selectedTool)
            }
            .navigationTitle("Annotate")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        // Save annotated image
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Drawing Canvas View (Simplified)

struct DrawingCanvasView: View {
    @Binding var annotations: [DrawingAnnotation]
    let tool: DrawingTool

    var body: some View {
        Canvas { context, size in
            // Drawing implementation would go here
            // This is a placeholder for the actual drawing canvas
        }
    }
}

// MARK: - Drawing Toolbar

struct DrawingToolbar: View {
    @Binding var selectedTool: DrawingTool

    var body: some View {
        HStack(spacing: 20) {
            ToolButton(
                icon: "pencil",
                isSelected: true,
                action: {
                    selectedTool = .pen(color: .red, width: 3)
                }
            )

            ToolButton(
                icon: "highlighter",
                isSelected: false,
                action: {
                    selectedTool = .highlighter(color: .yellow)
                }
            )

            ToolButton(
                icon: "circle",
                isSelected: false,
                action: {
                    selectedTool = .shapes(.circle)
                }
            )

            ToolButton(
                icon: "eraser",
                isSelected: false,
                action: {
                    selectedTool = .eraser
                }
            )
        }
        .padding()
        .background(Color(.systemBackground))
    }
}

struct ToolButton: View {
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(isSelected ? .white : .primary)
                .frame(width: 44, height: 44)
                .background(isSelected ? Color.blue : Color(.systemGray6))
                .clipShape(Circle())
        }
    }
}

// MARK: - Preview

#Preview {
    PhotoScannerView(coordinator: AppCoordinator())
}
