# BlockWorld — Godot 4 rebuild

This branch is the Godot 4 version. The earlier Three.js web prototype remains on the `main` branch.

## Project and validation
- Godot 4 Mobile renderer.
- Android export preset targeting arm64 devices (minimum Android SDK 23, target SDK 35).
- GitHub Actions validates the Godot project and runs the functional ore mining, pickup, and save/load integration tests.
- A separate Android build workflow attempts to export a debug APK and uploads it as a workflow artifact when successful.

## Important testing limits
A successful headless integration test or Android APK export does not prove the game runs correctly on a physical phone. Touch controls, performance, rendering, installation, and save persistence still require testing on a real Android device.

## Current controls
Desktop prototype: WASD or arrow keys to move, Space to jump, mouse to look around. Mobile touch controls are implemented in the game UI and still need real-device verification.
