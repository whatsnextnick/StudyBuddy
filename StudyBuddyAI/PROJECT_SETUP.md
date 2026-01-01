# StudyBuddy AI - Xcode Project Setup Guide

## Complete Setup Instructions

### Step 1: Create Xcode Project

1. Open Xcode 15+
2. File > New > Project
3. Select **iOS** > **App**
4. Configure project:
   - Product Name: `StudyBuddyAI`
   - Team: Select your team
   - Organization Identifier: `com.yourcompany`
   - Interface: **SwiftUI**
   - Language: **Swift**
   - Storage: **SwiftData**
   - Include Tests: ✅

### Step 2: Project Structure Setup

Create the following groups in Xcode:

```
StudyBuddyAI/
├── App/
│   └── StudyBuddyAIApp.swift
├── Views/
│   ├── ContentView.swift
│   ├── AIChatView.swift
│   ├── PhotoScannerView.swift
│   ├── VoiceConversationView.swift
│   ├── ProgressDashboardView.swift
│   └── AnimationUtilities.swift
├── ViewModels/
│   └── ChatViewModel.swift
├── Coordinators/
│   └── AppCoordinator.swift
├── Models/
│   └── DataModels.swift
├── Repositories/
│   └── DataRepository.swift
├── Services/
│   ├── VoiceSessionManager.swift
│   └── HomeworkPhotoHelper.swift
├── ML/
│   └── TinyLMManager.swift
└── Resources/
    ├── Info.plist
    ├── PrivacyInfo.xcprivacy
    └── Assets.xcassets
```

### Step 3: Add Framework Dependencies

#### Target Settings > Frameworks, Libraries, and Embedded Content

Add these system frameworks:
- **AVFoundation.framework**
- **Vision.framework**
- **Speech.framework**
- **RealityKit.framework**
- **CoreML.framework**
- **Photos.framework**
- **PhotosUI.framework**

#### Build Settings

Set these build settings:
- iOS Deployment Target: **17.0**
- Swift Language Version: **5.9**
- Enable SwiftUI: **Yes**

### Step 4: Configure Info.plist

Copy the provided `Info.plist` content or add these keys:

```xml
<!-- Camera Permission -->
<key>NSCameraUsageDescription</key>
<string>StudyBuddy AI needs camera access to scan homework problems.</string>

<!-- Photo Library Permission -->
<key>NSPhotoLibraryUsageDescription</key>
<string>StudyBuddy AI needs photo library access to analyze homework images.</string>

<!-- Microphone Permission -->
<key>NSMicrophoneUsageDescription</key>
<string>StudyBuddy AI uses your microphone for voice conversations.</string>

<!-- Speech Recognition Permission -->
<key>NSSpeechRecognitionUsageDescription</key>
<string>StudyBuddy AI uses speech recognition to understand your questions.</string>
```

### Step 5: Add Core ML Model

1. **Obtain TinyLM Model**
   - Create or download TinyLM-2B Core ML model
   - Ensure it's in `.mlmodelc` format

2. **Add to Project**
   - Drag `TinyLM-2B.mlmodelc` into Xcode
   - Check "Copy items if needed"
   - Target membership: StudyBuddyAI

3. **Verify Model**
   - Select model in Project Navigator
   - Check Model Class is generated
   - Review input/output specifications

### Step 6: Configure SwiftData

In `StudyBuddyAIApp.swift`, ensure ModelContainer includes all models:

```swift
let schema = Schema([
    StudentProfile.self,
    HomeworkSession.self,
    QuestionHistory.self,
    VoiceRecording.self,
    PhotoAnnotation.self,
    Achievement.self
])
```

### Step 7: App Icons & Assets

#### App Icon
1. Create app icon at these sizes:
   - 1024x1024 (App Store)
   - 180x180 (iPhone 3x)
   - 120x120 (iPhone 2x)
   - 167x167 (iPad Pro)
   - 152x152 (iPad 2x)
   - 76x76 (iPad 1x)

2. Add to `Assets.xcassets/AppIcon`

#### Launch Screen
1. Create launch screen image
2. Add to `Assets.xcassets`
3. Configure in Info.plist

### Step 8: Privacy Manifest

1. Add `PrivacyInfo.xcprivacy` to project root
2. Ensure it's included in bundle resources
3. Verify in Build Phases > Copy Bundle Resources

### Step 9: Capabilities

Enable these capabilities in Target > Signing & Capabilities:

- ✅ **App Groups** (optional - for extensions)
- ✅ **Background Modes** > Audio
- ❌ **iCloud** (optional - for CloudKit sync)

### Step 10: Build Configurations

#### Debug Configuration
- Optimization Level: **None**
- Active Compilation Conditions: **DEBUG**
- Swift Optimization Level: **-Onone**

#### Release Configuration
- Optimization Level: **Fastest, Smallest**
- Swift Optimization Level: **-O**
- Strip Debug Symbols: **Yes**

### Step 11: Signing

#### Development
1. Select your team
2. Automatic signing
3. Development profile

#### Distribution
1. Manual signing
2. Distribution profile
3. App Store Connect certificate

### Step 12: Build & Test

```bash
# Clean build folder
⌘ + Shift + K

# Build
⌘ + B

# Run on simulator
⌘ + R

# Run tests
⌘ + U
```

### Step 13: SwiftLint Integration

1. Install SwiftLint:
   ```bash
   brew install swiftlint
   ```

2. Add Run Script Phase:
   - Target > Build Phases
   - Click + > New Run Script Phase
   - Script:
     ```bash
     if which swiftlint > /dev/null; then
       swiftlint
     else
       echo "warning: SwiftLint not installed"
     fi
     ```

### Step 14: File Organization

Import all provided source files:

1. **Models** → `StudyBuddyCore/Models/`
2. **Views** → `StudyBuddyAI/Views/`
3. **ViewModels** → `StudyBuddyAI/ViewModels/`
4. **Services** → `StudyBuddyCore/Services/`
5. **Managers** → `StudyBuddyML/Managers/`
6. **Repositories** → `StudyBuddyCore/Repositories/`

### Step 15: Simulator Testing

Test on these simulators:
- iPhone 15 Pro Max (iOS 17)
- iPhone 15 (iOS 17)
- iPad Pro 12.9" (iOS 17)
- iPad Air (iOS 17)

### Step 16: Verify Permissions

Run app and test:
1. Camera access prompt
2. Photo library access prompt
3. Microphone access prompt
4. Speech recognition prompt

### Common Issues & Solutions

#### Issue: Core ML Model Not Found
**Solution:** Ensure model is in Copy Bundle Resources

#### Issue: SwiftData Migration Error
**Solution:** Delete app from simulator, rebuild

#### Issue: Microphone Permission Denied
**Solution:** Reset simulator: Device > Erase All Content and Settings

#### Issue: Build Errors with @Observable
**Solution:** Set iOS deployment target to 17.0+

#### Issue: Speech Recognition Unavailable
**Solution:** Check device language settings, ensure English (US)

### Performance Testing

Use Instruments to profile:
- **Time Profiler** - CPU usage
- **Allocations** - Memory leaks
- **Core ML** - Model inference time
- **Network** - No network calls (all on-device)

### Pre-Release Checklist

- [ ] All permissions have usage descriptions
- [ ] Privacy manifest is complete
- [ ] App icons for all sizes
- [ ] Launch screen configured
- [ ] No hardcoded API keys
- [ ] All features tested on device
- [ ] Accessibility features work
- [ ] Dark mode support
- [ ] iPad layout verified
- [ ] App Store metadata ready

### Xcode Cloud Setup (Optional)

1. Create Xcode Cloud workflow
2. Configure build environment
3. Set up TestFlight distribution
4. Enable automatic builds on commit

### App Store Connect Setup

1. **Create App Record**
   - App Name: StudyBuddy AI
   - Primary Language: English
   - Bundle ID: com.yourcompany.StudyBuddyAI
   - SKU: STUDYBUDDYAI001

2. **App Information**
   - Category: Education
   - Content Rights: Own all rights
   - Age Rating: 4+

3. **Pricing**
   - Free (or set price)
   - All territories

### TestFlight Distribution

1. Archive app (Product > Archive)
2. Upload to App Store Connect
3. Wait for processing
4. Add internal testers
5. Add external testers (optional)
6. Collect feedback

### Final Build Steps

```bash
# 1. Clean project
Product > Clean Build Folder

# 2. Update version
# Increment CFBundleShortVersionString
# Increment CFBundleVersion

# 3. Archive
Product > Archive

# 4. Validate
Organizer > Validate App

# 5. Distribute
Organizer > Distribute App > App Store Connect
```

---

## Quick Start Commands

```bash
# Create project directory
mkdir -p StudyBuddyAI/StudyBuddyAI/Views
mkdir -p StudyBuddyAI/StudyBuddyCore/Models
mkdir -p StudyBuddyAI/StudyBuddyML/Managers

# Copy source files (assuming they're in current directory)
cp *.swift StudyBuddyAI/

# Open Xcode project
open StudyBuddyAI.xcodeproj
```

## Environment Variables

For development, consider using `.xcconfig` files:

**Debug.xcconfig:**
```
SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG
ENABLE_TESTABILITY = YES
```

**Release.xcconfig:**
```
SWIFT_OPTIMIZATION_LEVEL = -O
ENABLE_TESTABILITY = NO
```

## Continuous Integration

Sample GitHub Actions workflow:

```yaml
name: iOS Build
on: [push, pull_request]
jobs:
  build:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v2
      - name: Build
        run: xcodebuild -scheme StudyBuddyAI -destination 'platform=iOS Simulator,name=iPhone 15' build
```

---

**Need Help?** Check the main README.md for architecture details and feature documentation.
