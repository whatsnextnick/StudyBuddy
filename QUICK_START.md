# Quick Start - Build & Run on iPad Simulator

## ⚡ Fast Setup (5 minutes)

Since we have all the source code but need an Xcode project file, here's the fastest way to get running:

### Option 1: Use Xcode GUI (RECOMMENDED - 3 minutes)

1. **Open Xcode** (⌘ + Space, type "Xcode")

2. **Create New Project**
   - File > New > Project
   - Choose **iOS** > **App**
   - Click **Next**

3. **Configure Project**
   ```
   Product Name: StudyBuddyAI
   Team: [Your Team]
   Organization Identifier: com.yourcompany
   Interface: SwiftUI
   Language: Swift
   Storage: SwiftData
   ✅ Include Tests
   ```
   - Click **Next**

4. **Choose Location**
   - Navigate to: `/Users/tiffaniemonplaisir/Desktop/Nick_code/Study Budy AI/`
   - **IMPORTANT:** Choose "NewProject" as folder name (we'll merge later)
   - Click **Create**

5. **Replace Template Files**
   - In Xcode, **delete** these template files:
     - `ContentView.swift` (select > Delete > Move to Trash)
     - `StudyBuddyAIApp.swift` (select > Delete > Move to Trash)

6. **Add Our Source Files**
   - Right-click on `StudyBuddyAI` folder in Project Navigator
   - **Add Files to "StudyBuddyAI"...**
   - Navigate to `/Users/tiffaniemonplaisir/Desktop/Nick_code/Study Budy AI/StudyBuddyAI/`
   - Select **all folders**: `StudyBuddyAI`, `StudyBuddyCore`, `StudyBuddyML`
   - ✅ Check "Copy items if needed"
   - ✅ Check "Create groups"
   - Click **Add**

7. **Add Info.plist**
   - Drag `Info.plist` from our folder into Xcode
   - Target > Build Settings > Search "Info.plist"
   - Set **Info.plist File** to: `StudyBuddyAI/Info.plist`

8. **Add Frameworks**
   - Select project in Navigator
   - Select target > **General** tab
   - Scroll to **Frameworks, Libraries, and Embedded Content**
   - Click **+** and add:
     - AVFoundation.framework
     - Vision.framework
     - Speech.framework
     - RealityKit.framework
     - Photos.framework
     - PhotosUI.framework

9. **Set iOS Deployment Target**
   - Select target > **General** tab
   - **Minimum Deployments**: iOS 17.0

10. **Build & Run**
    - Select **iPad Air (11-inch) (M2)** simulator from device menu
    - Press ⌘ + R (or click ▶️ Run button)

### Option 2: Automated Setup (if you can install xcodegen)

```bash
# Install xcodegen
brew install xcodegen

# Navigate to project
cd "/Users/tiffaniemonplaisir/Desktop/Nick_code/Study Budy AI/StudyBuddyAI"

# Generate Xcode project
xcodegen generate

# Open in Xcode
open StudyBuddyAI.xcodeproj

# Select iPad Air simulator and run
```

## 🎯 After Creating the Project

Once the project is created, you can build and run using:

```bash
# From terminal
cd "/Users/tiffaniemonplaisir/Desktop/Nick_code/Study Budy AI/StudyBuddyAI"

# List available simulators
xcrun simctl list devices | grep -i "ipad air"

# Build for simulator
xcodebuild -project StudyBuddyAI.xcodeproj \
           -scheme StudyBuddyAI \
           -destination 'platform=iOS Simulator,name=iPad Air (11-inch) (M2)' \
           build

# Run on simulator
xcodebuild -project StudyBuddyAI.xcodeproj \
           -scheme StudyBuddyAI \
           -destination 'platform=iOS Simulator,name=iPad Air (11-inch) (M2)' \
           clean build test
```

## ⚠️ Important Notes

1. **Core ML Model**: The app expects `TinyLM-2B.mlmodelc` which isn't included. The app will work but AI features will use simulated responses.

2. **Simulators**: Make sure you have iPad simulators installed:
   - Xcode > Settings > Platforms > iOS
   - Download iPad Air (11-inch) simulator if not present

3. **Permissions**: First launch will ask for Camera, Microphone, Speech Recognition permissions

## 🐛 Troubleshooting

**Error: "No such module 'SwiftData'"**
- Ensure iOS Deployment Target is set to 17.0+

**Error: "Multiple commands produce Info.plist"**
- Build Settings > Packaging > Generate Info.plist File = NO

**Simulator not showing**
- Xcode > Settings > Platforms > Download iPad simulators

## ✅ Verification

After successful build, you should see:
- ✅ Onboarding screen with student name input
- ✅ Five tabs: Home, Chat, Photo, Voice, Progress
- ✅ Colorful, child-friendly UI
- ✅ No build errors or warnings (except missing Core ML model)

---

**Estimated Time**: 3-5 minutes
**Result**: Fully functional iOS app running on iPad Air simulator
