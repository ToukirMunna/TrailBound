# System Architecture & Technical Reference

**Project Name**: TrailBound  
**Engine**: Godot 4 (`gl_compatibility` renderer)  
**Targets**: Windows PC + Web (HTML5) first; Android APK later (`C:\Android\Sdk`)  
**Orientation**: Landscape-locked (`1280x720` base, `canvas_items` / `expand`)

---

## 1. Core Tech Stack
* **Engine & Language**: Godot 4.x + typed GDScript
* **Renderer**: Compatibility (`gl_compatibility`) for cross-platform PC & WebGL/mobile browser performance
* **Physics**: `RigidBody3D` dirt bike with progressive dual `RayCast3D` spring-damper suspension, slope-aligned traction, surface-aware grip, rear-brake drift, wheelie pitch, 5-gear transmission, and stunt detection
* **World**: Procedural faceted low-poly countryside heightmap (`TerrainData` + `TerrainBuilder`), `MultiMeshInstance3D` birch/pine/oak forests + wind-swaying grass & wildflowers (`FoliageScatter`), farmstead/bridge/mountains/clouds (`WorldLandmarks`), 10-checkpoint circuit (`TrailCheckpoints`), and dynamic Sunny/Sunset/Rainstorm weather (`WeatherController`)
* **Audio**: Dual-layer RPM crossfaded 4-stroke engine, surface-switched dirt/grass loops, drift skid, wind rush, gear shift pop, landing thud, crash, checkpoint/lap chimes, birdsong, rain bed, and thunder
* **Input**: Unified input state (`InputController` autoload) combining Keyboard, Gamepad, and landscape Touch controls
* **UI / HUD**: CanvasLayer-based tachometer, `km/h` speedometer, gear/RPM/surface readout, lap/checkpoint timer, stunt toast feed, live minimap, weather/headlight/camera quick pills, collapsible help overlay, wipeout banner, and touch controls

---

## 2. Workspace & Repository Structure

```text
TrailBound/
├── .gitignore            <-- Ignores .godot/ cache and export artifacts
├── AGENTS.md             <-- Machine contract & coding invariants
├── ARCHITECTURE.md       <-- System architecture & scene/script map
├── README.md             <-- Project overview & Tier 1-3 roadmap
├── project.godot         <-- Godot 4 project configuration
├── reference/frames/     <-- 12 gameplay reference frames
├── assets/
│   └── audio/            <-- 14 seamless WAV SFX & ambient loops
├── scenes/
│   ├── main/             <-- Main entry scene
│   ├── bike/             <-- DirtBike scene (physics, visuals, audio, VFX)
│   ├── world/            <-- Countryside world scene (TestTrack.tscn)
│   └── ui/               <-- HUD, minimap & touch controls scene
└── scripts/
    ├── core/             <-- Autoloads (InputController, GameEvents)
    ├── bike/             <-- dirt_bike, bike_transmission, bike_stunts, bike_visuals, rider_visuals, bike_vfx, bike_audio
    ├── camera/           <-- chase_camera (multi-mode, banking, impact dip, terrain floor clamp)
    ├── world/            <-- terrain_data, terrain_builder, foliage_scatter, world_landmarks, trail_checkpoints, weather_controller, ambient_audio, test_track
    └── ui/               <-- hud, tachometer_gauge, minimap
```

---

## 3. Signal & Data Flow

* **`InputController` (Autoload)** -> normalizes Keyboard/Gamepad + Touch inputs (`throttle`, `brake`, `steer`, `lean`, `drift`, plus toggle triggers for respawn, headlight, weather, camera, and help).
* **`DirtBike` (`RigidBody3D`)** -> reads `InputController`, steps suspension, `BikeTransmission`, and `BikeStunts`, drives `BikeVisuals` + `RiderVisuals`, and emits `telemetry_updated`, `bike_dynamics_updated`, `gear_changed`, `surface_changed`, `landing_impact`, `stunt_recorded`, `headlight_toggled`, `wiped_out`, and `respawned` via `GameEvents`.
* **World Subsystems** -> `TerrainData` provides deterministic height/normal/trail/surface math; `TrailCheckpoints` emits `checkpoint_reached` and `lap_completed`; `WeatherController` drives lighting/fog/rain and emits `weather_changed` to sync `WorldLandmarks`, `DirtBike` headlight, `AmbientAudio`, and `HUD`.
* **`HUD` & `Minimap` (`CanvasLayer`)** -> subscribe strictly to `GameEvents` (and read-only `TerrainData` trail points) with zero physics coupling.
