#!/bin/bash

# StudyBuddy AI - Xcode Project Setup Script
# This script helps set up the Xcode project structure

set -e

echo "🚀 StudyBuddy AI - Xcode Project Setup"
echo "======================================"
echo ""

# Check if Xcode is installed
if ! command -v xcodebuild &> /dev/null; then
    echo "❌ Error: Xcode is not installed"
    echo "Please install Xcode from the App Store"
    exit 1
fi

echo "✅ Xcode is installed"
echo ""

# Get Xcode version
XCODE_VERSION=$(xcodebuild -version | head -n 1)
echo "📱 $XCODE_VERSION"
echo ""

# Check current directory
CURRENT_DIR=$(pwd)
echo "📂 Current directory: $CURRENT_DIR"
echo ""

# List Swift files
echo "📝 Found Swift source files:"
find . -name "*.swift" -type f | wc -l | xargs echo "   Total files:"
echo ""

# Check for required files
echo "🔍 Checking project files..."

required_files=(
    "StudyBuddyAI/StudyBuddyAIApp.swift"
    "StudyBuddyAI/Views/ContentView.swift"
    "StudyBuddyCore/Models/DataModels.swift"
    "Info.plist"
)

all_found=true
for file in "${required_files[@]}"; do
    if [ -f "$file" ]; then
        echo "   ✅ $file"
    else
        echo "   ❌ Missing: $file"
        all_found=false
    fi
done
echo ""

if [ "$all_found" = false ]; then
    echo "❌ Some required files are missing"
    echo "Please ensure all source files are in place"
    exit 1
fi

echo "✅ All required source files found"
echo ""

# Instructions for creating Xcode project
echo "📋 NEXT STEPS TO CREATE XCODE PROJECT:"
echo "======================================"
echo ""
echo "Since we don't have an .xcodeproj file yet, you need to create one."
echo "Here are your options:"
echo ""
echo "OPTION 1: Create in Xcode GUI (RECOMMENDED)"
echo "-------------------------------------------"
echo "1. Open Xcode"
echo "2. File > New > Project"
echo "3. Choose 'iOS' > 'App'"
echo "4. Product Name: StudyBuddyAI"
echo "5. Interface: SwiftUI"
echo "6. Storage: SwiftData"
echo "7. Language: Swift"
echo "8. Choose save location: $(dirname $CURRENT_DIR)"
echo "9. Delete the template files Xcode creates"
echo "10. Drag and drop our source files into the project"
echo "11. Add frameworks: AVFoundation, Vision, Speech, RealityKit, Photos, PhotosUI"
echo "12. Set iOS Deployment Target to 17.0"
echo "13. Build and Run!"
echo ""
echo "OPTION 2: Use this automated helper (experimental)"
echo "-------------------------------------------------"
echo "Run: open -a Xcode ."
echo "Then follow Option 1 steps manually"
echo ""

# Offer to open Xcode
read -p "Would you like to open this directory in Xcode now? (y/n) " -n 1 -r
echo ""
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "🚀 Opening Xcode..."
    open -a Xcode .
    echo ""
    echo "✅ Xcode opened!"
    echo "Now follow the steps above to create the project"
else
    echo "👍 Okay, you can open Xcode manually when ready"
fi

echo ""
echo "📚 For detailed instructions, see: PROJECT_SETUP.md"
echo ""
echo "🎉 Setup script complete!"
