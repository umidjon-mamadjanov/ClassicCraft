# ClassicCraft

ClassicCraft is an independent, offline, single-player voxel sandbox prototype for Android, inspired by the early creative-era block-building games.

Built with **Godot 4.4.1** and GDScript. No game server or internet connection is required at runtime.

## Current features

- Procedurally generated 32 × 32 terrain with configurable seed.
- Four terrain chunks with combined meshes that omit hidden internal faces.
- Terrain collision and first-person player controller.
- Keyboard/mouse controls and Android touch controls.
- Break and place Grass, Dirt, and Stone blocks.
- Selectable block type.
- Main menu with world creation, custom name, and seed input.
- Local saved-world list and continue/resume flow.
- Per-world JSON save files, including block edits and world metadata.
- Save on app pause and close.
- Automated headless startup, voxel interaction, and save/load integration tests.
- Android debug APK built by GitHub Actions.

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
3. Open the folder containing `project.godot`.
4. Run the project.

For Android export from a local computer, install the matching Godot export templates, OpenJDK 17, and the Android SDK, then use the Android export preset.

## Project layout

    ClassicCraft/
    ├── .github/workflows/android.yml
    ├── scenes/
    │   ├── main_menu.tscn
    │   ├── game_world.tscn
    │   └── main.tscn
    ├── scripts/
    │   ├── game_session.gd
    │   ├── main_menu.gd
    │   ├── player.gd
    │   └── world.gd
    ├── tests/smoke_test.gd
    ├── project.godot
    ├── export_presets.cfg
    └── README.md

## Roadmap

- [ ] Dynamic chunk streaming and larger worlds
- [ ] Textured block atlas and additional block types
- [ ] Inventory and visual hotbar
- [ ] Pause menu and in-game settings
- [ ] Performance profiling and device testing on Android
- [ ] Release signing and distribution preparation

## Project status

Early playable prototype. The world menu, local save slots, basic block editing, and automated Android export are implemented. Actual gameplay still needs testing on physical Android hardware.

ClassicCraft is an independent fan project and is not affiliated with or endorsed by Mojang or Microsoft. Minecraft is a trademark of Microsoft Corporation.
