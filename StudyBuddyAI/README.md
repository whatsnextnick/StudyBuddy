# StudyBuddy AI - Educational iOS App

An iOS educational app built with SwiftUI and Swift 5.9+ for K-5 students to get homework help using on-device AI.

## Project Overview

**App Name:** StudyBuddy AI
**Target:** iOS 17.0+
**Platforms:** iPhone & iPad
**Architecture:** MVVM with Repository Pattern
**AI:** On-device Core ML (TinyLM)

## Features

### Core Functionality
- ✅ **AI Chat Tutor** - Text-based homework help with hint/answer modes
- ✅ **Voice Conversations** - Speech-to-text and text-to-speech interactions
- ✅ **Photo Scanner** - Vision framework text detection for homework problems
- ✅ **Progress Tracking** - Statistics and achievements system
- ✅ **Parent Controls** - Time limits, content filtering, and reports

### Technical Features
- On-device AI processing (no external API calls)
- Real-time speech recognition with auto-detection
- Vision framework for text extraction from images
- SwiftData for local persistence
- Haptic feedback and animations
- AR rewards system (RealityKit)
- Accessibility support (VoiceOver, dyslexia mode)

## Project Structure

```
StudyBuddyAI/
├── StudyBuddyAI/              # Main app module
│   ├── Views/                 # SwiftUI views
│   │   ├── ContentView.swift
│   │   ├── AIChatView.swift
│   │   ├── PhotoScannerView.swift
│   │   ├── VoiceConversationView.swift
│   │   ├── ProgressDashboardView.swift
│   │   └── AnimationUtilities.swift
│   ├── ViewModels/            # Business logic
│   │   └── ChatViewModel.swift
│   ├── Coordinators/          # Navigation
│   │   └── AppCoordinator.swift
│   ├── Resources/             # Assets and config
│   │   ├── Info.plist
│   │   └── PrivacyInfo.xcprivacy
│   └── StudyBuddyAIApp.swift  # App entry point
│
├── StudyBuddyCore/            # Shared business logic
│   ├── Models/                # SwiftData models
│   │   └── DataModels.swift
│   ├── Repositories/          # Data access layer
│   │   └── DataRepository.swift
│   └── Services/              # Business services
│       ├── VoiceSessionManager.swift
│       └── HomeworkPhotoHelper.swift
│
└── StudyBuddyML/              # ML/AI module
    └── Managers/
        └── TinyLMManager.swift
```

## Data Models

### SwiftData Models

1. **StudentProfile** - Student information and settings
2. **HomeworkSession** - Individual study sessions
3. **QuestionHistory** - Q&A history for learning
4. **VoiceRecording** - Voice conversation data
5. **PhotoAnnotation** - Homework photo metadata
6. **Achievement** - Gamification badges

## Key Components

### 1. TinyLMManager
- Loads Core ML model (TinyLM-2B.mlmodelc)
- Generates educational responses
- Rate limiting for safety
- Response caching
- Grade-level prompt engineering

### 2. VoiceSessionManager
- Audio recording with AVAudioRecorder
- Speech-to-text with SFSpeechRecognizer
- Text-to-speech with AVSpeechSynthesizer
- Real-time waveform visualization
- Voice activity detection

### 3. HomeworkPhotoHelper
- Text recognition with VNRecognizeTextRequest
- Math problem detection
- Image enhancement
- Drawing annotation support
- Document scanning

### 4. Repository Pattern
- StudentProfileRepository
- HomeworkSessionRepository
- QuestionHistoryRepository
- AchievementRepository

## Setup Instructions

### Requirements
- Xcode 15+
- iOS 17.0+ SDK
- Swift 5.9+
- Core ML model file: `TinyLM-2B.mlmodelc`

### Installation

1. **Clone the Repository**
   ```bash
   git clone <repository-url>
   cd StudyBuddyAI
   ```

2. **Add Core ML Model**
   - Place your `TinyLM-2B.mlmodelc` file in `StudyBuddyML/Resources/`
   - Add to Xcode project (drag & drop)

3. **Configure Signing**
   - Open `StudyBuddyAI.xcodeproj`
   - Select target > Signing & Capabilities
   - Select your development team
   - Update bundle identifier

4. **Build & Run**
   - Select iPhone or iPad simulator/device
   - Press ⌘R to build and run

### Permissions

The app requires these permissions (configured in Info.plist):
- **Camera** - For scanning homework
- **Photo Library** - For selecting images
- **Microphone** - For voice conversations
- **Speech Recognition** - For transcription

## Architecture

### MVVM Pattern
```
View ←→ ViewModel ←→ Repository ←→ SwiftData
                ↓
            Services (AI, Voice, Photo)
```

### Coordinator Pattern
- Centralized navigation management
- Deep linking support
- Tab-based routing

### Dependency Injection
- Protocol-based services
- Constructor injection in ViewModels
- Testable architecture

## Features by View

### Home Dashboard
- Student greeting with avatar
- Quick action buttons
- Daily streak counter
- Recent sessions list

### AI Chat
- Message bubble interface
- Subject selector
- Hint/Answer toggle
- Photo attachment support
- Real-time typing indicator

### Photo Scanner
- Camera capture
- Photo library selection
- Vision text detection
- Drawing annotation tools
- Problem highlighting

### Voice Conversation
- Large microphone button
- Real-time waveform
- Live transcript display
- Conversation history
- Auto-detection of silence

### Progress Dashboard
- Session statistics
- Subject breakdown chart
- Weekly activity graph
- Achievement badges
- Time tracking

### Parent Controls
- Session time limits
- Subject preferences
- Dyslexia mode toggle
- Export progress reports
- Content filtering settings

## Animations & UX

### Custom Animations
- Confetti for achievements
- Success checkmark animation
- Shimmer loading effect
- Pulse and bounce effects
- Slide-in transitions

### Haptic Feedback
- Impact feedback on actions
- Notification feedback for achievements
- Selection feedback for toggles

### AR Rewards
- RealityKit integration
- 3D badge rendering
- Interactive achievement scenes

## Privacy & Safety

### On-Device Processing
- All AI inference runs locally
- No data sent to external servers
- Secure local storage with SwiftData

### Content Filtering
- Age-appropriate response validation
- Inappropriate keyword blocking
- Homework-focused guidance

### Parental Controls
- Session time limits (20-minute breaks)
- Subject filtering
- Activity reports
- Content moderation

## Testing

### Unit Tests
Create tests for:
- TinyLMManager response generation
- VoiceSessionManager audio handling
- Repository CRUD operations
- ViewModel business logic

### UI Tests
Test flows for:
- Onboarding completion
- Chat message sending
- Photo scanning process
- Voice recording workflow

## Deployment

### App Store Submission

1. **Update Version**
   - Increment CFBundleShortVersionString
   - Update CFBundleVersion

2. **Archive**
   - Product > Archive
   - Validate app

3. **Submit**
   - Upload to App Store Connect
   - Fill in metadata
   - Add screenshots
   - Submit for review

### App Store Assets

**Screenshots Required:**
- iPhone 6.7" (iPhone 15 Pro Max)
- iPhone 6.5" (iPhone 14 Plus)
- iPad Pro 12.9" (6th gen)

**App Preview Video:**
- 15-30 seconds
- Show key features
- No audio required

## Performance Optimization

- Lazy loading for chat history
- Image caching for homework photos
- Model preloading on app launch
- Background audio cleanup
- Memory-efficient Core ML inference

## Accessibility

- VoiceOver support throughout
- Dynamic Type support
- High contrast mode
- Dyslexia-friendly font option (OpenDyslexic)
- Haptic alternatives for audio cues

## Future Enhancements

- [ ] CloudKit sync for multi-device
- [ ] Offline mode improvements
- [ ] Advanced drawing tools
- [ ] More AR reward scenes
- [ ] Multi-language support
- [ ] Teacher dashboard
- [ ] Classroom integration

## License

Copyright © 2024. All rights reserved.

## Support

For issues or questions, please contact support or file an issue in the repository.

---

**Built with ❤️ for K-5 learners**
