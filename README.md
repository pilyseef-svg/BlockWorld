# BlockWorld — Unity rebuild

This branch is the clean Unity rebuild. The earlier Godot prototype is preserved on `godot-rebuild`; the original Three.js web prototype remains on `main`.

## Current status
- Unity project scaffold targeting Unity 2022.3 LTS.
- Runtime-generated block field, simple trees and rocks, directional lighting and distance fog.
- Player prototype with CharacterController, keyboard fallback, left-side touch movement, right-side touch camera look, and a jump control.
- A Unity startup scene and Android-first project structure are in place.

## Development roadmap
1. Replace placeholder geometry with optimized voxel chunks and authored materials.
2. Add resource nodes, mining, physical drops and pickup.
3. Add dynamic inventory and backpack tiers without item loss.
4. Add crafting, tools, equipment, survival systems and world persistence.
5. Build a coherent art direction, UI, sound, animation and mobile quality settings.
6. Configure Android build automation and verify the APK on a physical Redmi Note 9S.

## Important testing limits
This is an initial prototype scaffold, not a finished game and not an APK. The Unity editor/build pipeline has not yet been run in this environment. Touch controls, rendering, performance, installation and save persistence still require verification on a real Android device.
