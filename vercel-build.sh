#!/bin/bash
set -e

# Clone Flutter stable if not already present
if [ ! -d "flutter" ]; then
  echo "Cloning Flutter stable SDK..."
  git clone https://github.com/flutter/flutter.git --branch stable --depth 1 flutter
else
  echo "Flutter directory exists, using cached SDK..."
fi

# Add Flutter to PATH
export PATH="$PATH:$(pwd)/flutter/bin"

echo "Flutter version check:"
flutter --version

echo "Installing project dependencies..."
flutter pub get

echo "Compiling Flutter Web release..."
flutter build web --release --no-tree-shake-icons

echo "Flutter Web build finished successfully for Vercel deployment!"
