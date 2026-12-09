# TrailBound (Working Title)

A stylized low-poly 3D off-road dirt bike game inspired by the reference gameplay video, targeted for **Godot 4**.

---

## Reference Frames
12 evenly spaced frames extracted from the ~8-minute (`1280x720`, 30 fps) reference video are stored in [`reference/frames/`](./reference/frames/).

### Key Features Observed in Reference
- **Core Gameplay:** Third-person off-road dirt bike riding with leaning, hill climbing, dust/tire trails, 5-gear RPM + speedometer HUD (`0–100 km/h`), and wipeout/bail-off crashes.
- **Open Countryside Map:** Rolling green hills, dirt trail loops with a bottom-right minimap, pine/birch forests, cliffs/waterfalls, red trail flags, wheat & corn fields, a wooden bridge, an NPC tractor, and a farmstead (house, shed, fences).
- **Dynamic Weather & Companions:** Day/night + rainstorm cycle with rain particles, ground ripples, lit house windows, streetlamps, a working bike headlight, and a companion dog that follows/sits near the rider.

---

## Planned Approach & Scope Tiers

1. **Tier 1 — Riding Prototype ("Is it fun to ride?")**
   - Raycast-suspension dirt bike controller (throttle, brake, lean/drift, air control, crash/respawn).
   - Simple hilly test track with ramps.
   - Chase camera + Gear/RPM/Speedometer HUD.

2. **Tier 2 — Trail Loop (Vertical Slice)**
   - Heightmap countryside terrain with a dirt trail loop.
   - Low-poly trees, rocks, fences, trail flags/checkpoints, and a minimap.
   - Basic audio (engine RPM pitch loop, dirt/grass tire sound, crash).

3. **Tier 3 — Living World & Atmosphere**
   - Dynamic weather & lighting (sunny -> rainstorm + headlight + lit windows).
   - Farmstead, crop fields, NPC tractor on a `Path3D`, and companion dog.

---

## Next Steps (When Opening This Workspace)
- Confirm the project name (`TrailBound` or another title).
- Confirm Godot 4 setup and whether we will use free CC0 low-poly `.glb` packs (e.g., Quaternius / Kenney) or custom Blender models.
- Align on Tier 1 details before writing the first Godot scenes and scripts.
