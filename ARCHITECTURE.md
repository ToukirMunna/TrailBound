# System Architecture & Technical Reference

**Project Name**: TrailBound  
**Engine**: Godot 4 (`gl_compatibility` renderer)  
**Targets**: Windows PC + Web (HTML5) first; Android APK later (`C:\Android\Sdk`)  
**Orientation**: Landscape-locked (`1280x720` base, `canvas_items` / `expand`)

---

## 1. Core Tech Stack
* **Engine & Language**: Godot 4.x + GDScript (typed GDScript preferred)
* **Renderer**: Compatibility (`gl_compatibility`) for cross-platform PC & WebGL/mobile browser performance
* **Physics**: `RigidBody3D` dirt bike with dual `RayCast3D` spring-damper suspension
* **Input**: Unified input state (`InputController` autoload) combining Keyboard, Gamepad, and landscape Touch controls
* **UI / HUD**: CanvasLayer-based minimalist tachometer, `km/h` speedometer, gear/RPM readout, wipeout banner, and auto-detected touch overlay

---

## 2. Workspace & Repository Structure

```text
TrailBound/
├── .gitignore            <-- Ignores .godot/ cache and export artifacts
├── AGENTS.md             <-- Machine contract & coding invariants
├── ARCHITECTURE.md       <-- System architecture & scene/script map
├── LOGS.md               <-- Audit history (2-line prepended entries)
├── README.md             <-- Project overview & Tier 1-3 roadmap
├── project.godot         <-- Godot 4 project configuration
├── reference/frames/     <-- 12 gameplay reference frames
├── assets/               <-- Materials, textures, audio, models (Tier 2+)
├── scenes/
│   ├── main/             <-- Main entry scene
│   ├── bike/             <-- DirtBike scene & rider placeholder
│   ├── world/            <-- TestTrack (Tier 1) & countryside map (Tier 2+)
│   └── ui/               <-- HUD & TouchControls scenes
└── scripts/
    ├── core/             <-- Autoloads (InputController, GameEvents)
    ├── bike/             <-- Bike physics, suspension, transmission, wipeout
    ├── camera/           <-- Chase camera controller
    ├── world/            <-- Track/world helpers
    └── ui/               <-- HUD, tachometer drawing, touch controls
```

---

## 3. Signal & Data Flow

* **`InputController` (Autoload)** -> normalizes Keyboard/Gamepad + Touch button inputs into `throttle`, `brake`, `steer`, `lean`, and `respawn_pressed`.
* **`DirtBike` (`RigidBody3D`)** -> reads `InputController`, steps suspension/transmission/wipeout, and emits `telemetry_updated(speed_kmh, rpm, gear)` and `wiped_out(reason)` / `respawned()` via `GameEvents`.
* **`HUD` (`CanvasLayer`)** -> subscribes to `GameEvents` signals to update the arc gauge, labels, and wipeout banner with zero physics coupling.
