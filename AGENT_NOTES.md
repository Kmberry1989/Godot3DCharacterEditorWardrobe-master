# Agent Developer Notes

## Project Overview
Godot 3D Character Editor and Wardrobe system.
- **Engine**: Godot 3.x (implied by `Spatial`, `KinematicBody` usage).
- **Language**: GDScript.

## Key Directories & Files
- `characters/`: Character scenes and assets.
  - `KyleUn.tscn`: The main player character scene used in-game.
  - `base_actor/base_character.glb`: The raw 3D model import.
- `src/character_editor/`: Editor logic.
  - `Actor_Mesh_Equipment.gd`: Manages clothing attachment to `Skeleton`.
  - `Character_Mannequin_Camera.gd`: Editor camera control (Orbit/Zoom).
- `src/game/`: Gameplay logic.
  - `Player.gd`: Player controller (movement, input).
  - `NetworkManager.gd`: Autoload for multiplayer logic.

## Architecture Insights

### Character Structure (Container Method)
To fix rotation/orientation issues without breaking movement logic:
1. **Root**: `KinematicBody` (Game) or `Spatial` (Editor). Handles physics/logic.
2. **Container/Model Node**: `base_character` (The GLB instance). **Rotate this node** to fix facing direction (e.g., -90 Y).
3. **Children**: `Skeleton`, `MeshInstance` (Clothes).
*Note: Do NOT rotate the Root node for visual fixing; it messes up `move_and_slide` vectors.*

### Equipment System
`Actor_Mesh_Equipment.gd` recursively finds nodes named "hair", "torso", "legs", etc., and replaces them or hides/shows them. Clothes are parented to the Skeleton to animate with it.

### Camera Control
`Character_Mannequin_Camera.gd` supports:
- **Animations**: Predefined spins to focus on body parts.
- **Manual Orbit**: Right-click drag (desktop) or one-finger drag (mobile).
- **Zoom**: Scroll (desktop) or pinch (mobile).
- **Pivot**: Rotates around a fixed pivot point (Character Center).
