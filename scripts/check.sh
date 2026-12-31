#!/usr/bin/env sh
set -eu

echo "Running flutter analyze..."
flutter analyze

echo "Running flutter test..."
flutter test

echo "All checks passed."
