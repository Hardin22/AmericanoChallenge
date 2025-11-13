#!/bin/bash

# Script per configurare i test in NeoChess
# Usage: bash setup_tests.sh

set -e

echo "🔧 Configuring NeoChess Test Target..."

PROJECT_DIR="/Users/francesco/Desktop/NeoChess"
cd "$PROJECT_DIR"

# Check if Xcode is available
if ! command -v xcodebuild &> /dev/null; then
    echo "❌ xcodebuild not found. Please install Xcode."
    exit 1
fi

# Verifica che i file di test esistano
if [ ! -f "NeoChess/NeoChessTests/MockFirestoreService.swift" ]; then
    echo "❌ Test files not found!"
    exit 1
fi

echo "✅ Test files found"

# Prova a buildare il progetto
echo "🔨 Building project..."
xcodebuild -project NeoChess.xcodeproj -scheme NeoChess -destination 'platform=iOS Simulator,name=iPhone 15' build

# Cerca il test target
echo "🔍 Looking for test targets..."
xcodebuild -project NeoChess.xcodeproj -list

echo ""
echo "⚠️  MANUAL SETUP REQUIRED"
echo ""
echo "I test files exist but need to be added to an Xcode test target."
echo ""
echo "Follow these steps:"
echo "1. Open Xcode: open NeoChess.xcodeproj"
echo "2. File → New → Target → Unit Testing Bundle"
echo "3. Name it: NeoChessTests"
echo "4. Add files: MockFirestoreService.swift, MatchmakingServiceTests.swift"
echo "5. Press Cmd+U to run tests"
echo ""
echo "Or follow the guide in TEST_EXECUTION_GUIDE.md"
