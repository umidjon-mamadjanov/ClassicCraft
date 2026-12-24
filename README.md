# ClassicCraft

ClassicCraft is an independent, offline, single-player voxel sandbox prototype for Android, inspired by the early creative-era block-building games.

It is built with **Godot 4.4.1** and GDScript. The project does not require a game server or an internet connection at runtime.

## Current prototype

- Procedurally generated 32 × 32 terrain.
- Seed-based terrain height generation.
- Combined terrain mesh that skips hidden internal faces.
- Terrain collision.
- First-person camera and movement.
- On-screen movement and jump controls for Android.
- Android APK build through GitHub Actions.

## Build an APK on GitHub

Every push to the main branch and every pull request targeting main starts the Android build workflow.

1. Open the repository's **Actions** tab.
2. Select **Build Android APK**.
3. Open the latest successful workflow run.
4. Download the **ClassicCraft-Android** artifact.
5. Extract the ZIP to get the APK file.

You can also start a build manually with **Actions → Build Android APK → Run workflow**.

The workflow creates a debug APK for testing. It is not a Play Store release build.

## Open locally in Godot

1. Install Godot 4.4.1.
2. Clone this repository.
3. Open the folder containing the project.godot file.
4. Run the project.

For Android export from a local computer, install the matching Godot export templates, OpenJDK 17, and the Android SDK, then use the Android export preset.

## Project layout

    ClassicCraft/
    ├── .github/workflows/android.yml
    ├── scenes/main.tscn
    ├── scripts/
    │   ├── player.gd
    │   └── world.gd
    ├── project.godot
    ├── export_presets.cfg
    └── README.md

## Roadmap

- [ ] Block selection, breaking, and placement
- [ ] Chunk-based world streaming
- [ ] World creation menu and seed input
- [ ] Local world save/load
- [ ] More classic block types and textures
- [ ] Performance profiling on Android

## Project status

Early prototype. The first build is intended to validate the Godot project, Android export pipeline, terrain generation, and touch controls.

ClassicCraft is an independent fan project and is not affiliated with or endorsed by Mojang or Microsoft. Minecraft is a trademark of Microsoft Corporation.
