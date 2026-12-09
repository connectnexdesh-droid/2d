# Penalty Strike 2D

A portrait-mode 2D penalty shootout prototype built with Godot 4.

## Current prototype
- Realistic-styled 2D football pitch, stadium, goal frame and net.
- Swipe-to-shoot controls (touch and mouse).
- Shot power and placement based on swipe direction and length.
- Goalkeeper dive and save logic.
- Five-shot penalty round, score, results and replay.
- Procedural graphics: no external art assets required.

## Open and run
1. Install Godot 4.2 or newer.
2. Clone or download this repository.
3. Open the project folder in Godot.
4. Run `scenes/main.tscn` or press F6 after opening the project.

## Controls
- On the menu, tap **PLAY**.
- During a shot, drag from the ball area near the bottom toward the goal, then release.
- Swipe further for more power and swipe left/right to choose placement.
- Tap after each result to continue.

## Android export
Install Android build templates and configure the Android SDK/JDK in Godot Editor settings. Then add an Android export preset and export an APK.

## Roadmap
- Improved player and goalkeeper sprite animation.
- Audio, crowd ambience and haptics.
- Difficulty settings and tournament mode.
- Bluetooth two-device multiplayer (planned; not included in this offline prototype yet).
