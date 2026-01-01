//
//  HomeworkPhotoHelper.swift
//  StudyBuddyCore
//
//  Vision framework integration for homework photo processing and text detection
//

import Foundation
import UIKit
import Vision
import VisionKit
import Observation
import os.log

// MARK: - Photo Error Types

enum PhotoError: LocalizedError {
    case cameraNotAvailable
    case photoLibraryPermissionDenied
    case imageProcessingFailed(String)
    case textRecognitionFailed(String)
    case noTextDetected
    case invalidImage

    var errorDescription: String? {
        switch self {
        case .cameraNotAvailable:
            return "Camera is not available on this device"
        case .photoLibraryPermissionDenied:
            return "Please allow photo library access in Settings"
        case .imageProcessingFailed(let message):
            return "Image processing failed: \(message)"
        case .textRecognitionFailed(let message):
            return "Text recognition failed: \(message)"
        case .noTextDetected:
            return "No text found in the image"
        case .invalidImage:
            return "Invalid or corrupted image"
        }
    }
}

// MARK: - Detected Text Result

struct DetectedTextResult {
    let fullText: String
    let textObservations: [VNRecognizedTextObservation]
    let confidence: Float
    let detectedProblems: [String]
    let containsMath: Bool
    let containsReading: Bool

    var boundingBoxes: [CGRect] {
        textObservations.map { $0.boundingBox }
    }
}

// MARK: - Drawing Tool Type

enum DrawingTool {
    case pen(color: UIColor, width: CGFloat)
    case highlighter(color: UIColor)
    case eraser
    case shapes(ShapeType)

    enum ShapeType {
        case circle
        case rectangle
        case arrow
    }
}

// MARK: - Homework Photo Helper

@Observable
final class HomeworkPhotoHelper {
    // MARK: - Properties

    private let logger = Logger(subsystem: "com.studybuddy.photo", category: "PhotoHelper")

    var isProcessing = false
    var detectedText: DetectedTextResult?
    var processedImage: UIImage?

    // MARK: - Text Recognition

    func recognizeText(in image: UIImage) async throws -> DetectedTextResult {
        guard let cgImage = image.cgImage else {
            throw PhotoError.invalidImage
        }

        isProcessing = true
        defer { isProcessing = false }

        logger.info("Starting text recognition")

        return try await withCheckedThrowingContinuation { continuation in
            let requestHandler = VNImageRequestHandler(cgImage: cgImage, options: [:])

            let request = VNRecognizeTextRequest { request, error in
                if let error = error {
                    continuation.resume(throwing: PhotoError.textRecognitionFailed(error.localizedDescription))
                    return
                }

                guard let observations = request.results as? [VNRecognizedTextObservation],
                      !observations.isEmpty else {
                    continuation.resume(throwing: PhotoError.noTextDetected)
                    return
                }

                do {
                    let result = try self.processTextObservations(observations)
                    continuation.resume(returning: result)
                } catch {
                    continuation.resume(throwing: error)
                }
            }

            // Configure for accuracy
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["en-US"]
            request.usesLanguageCorrection = true

            do {
                try requestHandler.perform([request])
            } catch {
                continuation.resume(throwing: PhotoError.textRecognitionFailed(error.localizedDescription))
            }
        }
    }

    private func processTextObservations(_ observations: [VNRecognizedTextObservation]) throws -> DetectedTextResult {
        var fullText = ""
        var allConfidences: [Float] = []
        var detectedProblems: [String] = []

        for observation in observations {
            guard let topCandidate = observation.topCandidates(1).first else { continue }

            fullText += topCandidate.string + "\n"
            allConfidences.append(topCandidate.confidence)

            // Detect math problems
            if let problem = extractMathProblem(from: topCandidate.string) {
                detectedProblems.append(problem)
            }
        }

        let averageConfidence = allConfidences.reduce(0, +) / Float(max(allConfidences.count, 1))

        let containsMath = detectsMathContent(fullText)
        let containsReading = detectsReadingContent(fullText)

        logger.info("Text recognition complete. Confidence: \(averageConfidence), Problems: \(detectedProblems.count)")

        return DetectedTextResult(
            fullText: fullText.trimmingCharacters(in: .whitespacesAndNewlines),
            textObservations: observations,
            confidence: averageConfidence,
            detectedProblems: detectedProblems,
            containsMath: containsMath,
            containsReading: containsReading
        )
    }

    // MARK: - Math Problem Detection

    private func extractMathProblem(from text: String) -> String? {
        // Patterns for common math problems
        let patterns = [
            #"\d+\s*[\+\-\×\÷]\s*\d+\s*=?"#,  // 5 + 3 =
            #"\d+\s*[+\-*/]\s*\d+\s*=?"#,      // 5 + 3 =
            #"What is \d+.*\d+"#,               // What is 5 + 3
            #"\d+\s*>\s*\d+"#,                 // 5 > 3
            #"\d+\s*<\s*\d+"#,                 // 5 < 3
        ]

        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
                let range = NSRange(text.startIndex..., in: text)
                if let match = regex.firstMatch(in: text, options: [], range: range) {
                    if let matchRange = Range(match.range, in: text) {
                        return String(text[matchRange])
                    }
                }
            }
        }

        return nil
    }

    private func detectsMathContent(_ text: String) -> Bool {
        let mathKeywords = ["add", "subtract", "multiply", "divide", "equals", "sum", "difference", "product", "quotient", "+", "-", "×", "÷", "="]
        let lowercasedText = text.lowercased()

        return mathKeywords.contains { lowercasedText.contains($0) }
    }

    private func detectsReadingContent(_ text: String) -> Bool {
        // Check for sentence structure and reading comprehension indicators
        let readingKeywords = ["read", "story", "paragraph", "sentence", "word", "character", "setting", "plot"]
        let lowercasedText = text.lowercased()

        // Check for proper sentences
        let hasSentences = text.contains(".") && text.split(separator: " ").count > 5

        return hasSentences || readingKeywords.contains { lowercasedText.contains($0) }
    }

    // MARK: - Image Enhancement

    func enhanceImage(_ image: UIImage) async -> UIImage {
        isProcessing = true
        defer { isProcessing = false }

        logger.info("Enhancing image")

        return await Task {
            guard let ciImage = CIImage(image: image) else { return image }

            // Apply filters
            let filter = CIFilter(name: "CIColorControls")
            filter?.setValue(ciImage, forKey: kCIInputImageKey)
            filter?.setValue(1.2, forKey: kCIInputContrastKey)
            filter?.setValue(0, forKey: kCIInputBrightnessKey)
            filter?.setValue(1.1, forKey: kCIInputSaturationKey)

            guard let outputImage = filter?.outputImage else { return image }

            let context = CIContext()
            guard let cgImage = context.createCGImage(outputImage, from: outputImage.extent) else {
                return image
            }

            return UIImage(cgImage: cgImage)
        }.value
    }

    func cropImage(_ image: UIImage, to rect: CGRect) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }

        // Convert UIKit coordinates to Core Graphics coordinates
        let scale = image.scale
        let scaledRect = CGRect(
            x: rect.origin.x * scale,
            y: rect.origin.y * scale,
            width: rect.size.width * scale,
            height: rect.size.height * scale
        )

        guard let croppedCGImage = cgImage.cropping(to: scaledRect) else { return nil }

        return UIImage(cgImage: croppedCGImage, scale: image.scale, orientation: image.imageOrientation)
    }

    // MARK: - Document Scanning

    func detectDocument(in image: UIImage) async throws -> VNRectangleObservation? {
        guard let cgImage = image.cgImage else {
            throw PhotoError.invalidImage
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNDetectRectanglesRequest { request, error in
                if let error = error {
                    continuation.resume(throwing: PhotoError.imageProcessingFailed(error.localizedDescription))
                    return
                }

                guard let observations = request.results as? [VNRectangleObservation],
                      let bestRectangle = observations.first else {
                    continuation.resume(returning: nil)
                    return
                }

                continuation.resume(returning: bestRectangle)
            }

            request.minimumAspectRatio = 0.3
            request.maximumAspectRatio = 1.0
            request.minimumSize = 0.2
            request.maximumObservations = 1

            let requestHandler = VNImageRequestHandler(cgImage: cgImage, options: [:])

            do {
                try requestHandler.perform([request])
            } catch {
                continuation.resume(throwing: PhotoError.imageProcessingFailed(error.localizedDescription))
            }
        }
    }

    // MARK: - Save and Share

    func saveToPhotoLibrary(_ image: UIImage) async throws {
        try await UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        logger.info("Image saved to photo library")
    }

    func saveAnnotatedImage(_ image: UIImage, withAnnotations annotations: UIImage) -> UIImage? {
        UIGraphicsBeginImageContextWithOptions(image.size, false, image.scale)
        defer { UIGraphicsEndImageContext() }

        image.draw(at: .zero)
        annotations.draw(at: .zero)

        return UIGraphicsGetImageFromCurrentImageContext()
    }

    func createShareableImage(originalImage: UIImage, detectedText: String, annotations: UIImage?) -> UIImage? {
        let size = originalImage.size
        let renderer = UIGraphicsImageRenderer(size: size)

        return renderer.image { context in
            // Draw original image
            originalImage.draw(at: .zero)

            // Draw annotations if available
            annotations?.draw(at: .zero, blendMode: .normal, alpha: 0.7)

            // Draw text overlay at bottom
            let textRect = CGRect(x: 0, y: size.height - 100, width: size.width, height: 100)
            let textBackground = UIBezierPath(rect: textRect)

            UIColor.black.withAlphaComponent(0.6).setFill()
            textBackground.fill()

            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.alignment = .center

            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 14),
                .foregroundColor: UIColor.white,
                .paragraphStyle: paragraphStyle
            ]

            let truncatedText = String(detectedText.prefix(100)) + (detectedText.count > 100 ? "..." : "")
            truncatedText.draw(in: textRect.insetBy(dx: 10, dy: 10), withAttributes: attributes)
        }
    }

    // MARK: - Storage

    func saveImageToDocuments(_ image: UIImage, withName name: String) throws -> URL {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsPath.appendingPathComponent("\(name).jpg")

        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw PhotoError.imageProcessingFailed("Could not convert image to JPEG")
        }

        try imageData.write(to: fileURL)
        logger.info("Image saved to: \(fileURL.path)")

        return fileURL
    }

    func loadImageFromDocuments(at url: URL) -> UIImage? {
        guard let imageData = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: imageData)
    }

    // MARK: - Cleanup

    func cleanupOldImages(olderThan days: Int = 30) {
        let fileManager = FileManager.default
        let documentsPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]

        do {
            let files = try fileManager.contentsOfDirectory(at: documentsPath, includingPropertiesForKeys: [.creationDateKey])

            for file in files where file.pathExtension == "jpg" || file.pathExtension == "png" {
                let attributes = try fileManager.attributesOfItem(atPath: file.path)
                if let creationDate = attributes[.creationDate] as? Date {
                    let daysSinceCreation = Calendar.current.dateComponents([.day], from: creationDate, to: Date()).day ?? 0

                    if daysSinceCreation > days {
                        try fileManager.removeItem(at: file)
                        logger.info("Deleted old image: \(file.lastPathComponent)")
                    }
                }
            }
        } catch {
            logger.error("Failed to cleanup images: \(error.localizedDescription)")
        }
    }
}

// MARK: - Drawing Canvas Support

struct DrawingAnnotation {
    let path: UIBezierPath
    let tool: DrawingTool
    let timestamp: Date

    init(path: UIBezierPath, tool: DrawingTool) {
        self.path = path
        self.tool = tool
        self.timestamp = Date()
    }
}

extension HomeworkPhotoHelper {
    func renderAnnotations(_ annotations: [DrawingAnnotation], on image: UIImage) -> UIImage? {
        UIGraphicsBeginImageContextWithOptions(image.size, false, image.scale)
        defer { UIGraphicsEndImageContext() }

        image.draw(at: .zero)

        for annotation in annotations {
            switch annotation.tool {
            case .pen(let color, let width):
                color.setStroke()
                annotation.path.lineWidth = width
                annotation.path.stroke()

            case .highlighter(let color):
                color.withAlphaComponent(0.3).setStroke()
                annotation.path.lineWidth = 20
                annotation.path.stroke()

            case .eraser:
                UIColor.clear.setStroke()
                annotation.path.lineWidth = 30
                annotation.path.stroke(with: .clear, alpha: 0)

            case .shapes(let shapeType):
                UIColor.red.setStroke()
                annotation.path.lineWidth = 3
                annotation.path.stroke()
            }
        }

        return UIGraphicsGetImageFromCurrentImageContext()
    }
}
