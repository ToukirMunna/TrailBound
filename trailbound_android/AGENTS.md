# TRAILBOUND ANDROID PORT — AGENT MANDATES & CODING INVARIANTS

### 1. Discussion Gate & Port Isolation
- Q&A/Discussion: NEVER edit project source files or run modifying commands. Chat first. Planning artifacts (`implementation_plan.md`, `walkthrough.md`) are permitted.
- Edit project code ONLY on explicit imperative instructions (e.g. "implement", "apply", "go ahead") or an approved `implementation_plan.md`.
- Pre-existing Work Inviolability: Inspect `git status` before editing. NEVER reset, overwrite, stash, or discard pre-existing user changes.
- Self-Contained Port Boundary: All Android port code, scenes, assets, and export configs live inside `trailbound_android/`. NEVER modify the root PC/Web Godot project (`../project.godot`, `../scenes/`, `../scripts/`, `../assets/`, `../AGENTS.md`) unless explicitly instructed.

### 2. Context Updates
- `trailbound_android/ARCHITECTURE.md`: Update ONLY on structural changes (new autoloads, scene subsystems, Android export/Gradle setup, mobile quality/HUD subsystems, or folder changes).

### 3. Git Protocol (Auto-Commit Only, No Push)
- Automatic Local Commits Only: Automatically `git add` and `git commit` every time after completing any implemented change or fix inside `trailbound_android/` (never on pure Q&A/discussion).
- NO Automatic Push: NEVER run `git push` unless the user explicitly asks to push.
- Author: `Toukir Munna <toukirahmhedmunna@gmail.com>`, branch: `main`.
- Secrets & Build Hygiene: Never commit `.godot/`, `*.apk`, `*.aab`, `*.keystore`, `*.jks`, local SDK/keystore credentials, or temporary build caches.

### 4. Architecture & Line Ceilings
- Max **50 lines** per GDScript function body (excluding signature).
- Max **250 lines** per `.gd` script file. Never exceed this limit.
- If a script or function approaches these limits, split cohesive responsibilities into child node components or helper scripts (e.g. `BikeSuspension`, `BikeTransmission`, `MobileQualityManager`).
- Strict Layer Separation:
  - `scripts/bike/`, `scripts/world/`, `scripts/camera/`: Physics & world logic only. Zero direct HUD/UI node references; emit signals or read-only state structs/dictionaries.
  - `scripts/core/`: Autoloads (`GameEvents`, `InputController`), mobile quality/settings, and shared constants.
  - `scripts/ui/` & `scenes/ui/`: Touch HUD & UI only. Listen to signals/state; zero physics math.

### 5. Mobile-First Ergonomics & Performance Invariants
- Renderer: **Compatibility (`gl_compatibility` / OpenGL ES 3.0)** for broad mid-range Android GPU support.
- Display & Orientation: `1280x720` base viewport, `canvas_items` stretch mode, `expand` aspect, **locked to Landscape** (`handheld/orientation = 0`), with safe-area padding for display cutouts/notches.
- Multi-Touch Controls: All primary riding actions (steer, throttle, brake, drift, lean, respawn, camera, weather, headlight) must work smoothly with simultaneous multi-touch thumb input without obstructing the trail ahead.
- Frame-Rate & Thermal Budget: Target stable 60 FPS (30 FPS minimum floor) on mid-range Android phones. Keep draw calls low (`MultiMeshInstance3D`), minimize per-frame allocations, and support scalable mobile graphics settings (grass density, shadow quality, 3D render scale).

### 6. Zero Emojis
- Emojis are strictly banned in UI, code, scene labels, and comments. Use clean Godot `StyleBox` styling, vector shapes, or plain text.

### 7. Pinned Sandbox Android Toolchain
- Engine: **Godot 4** (Linux x86_64 headless/CLI binary + official Android export templates stored outside git under `/home/spark/tools/godot/`).
- Java: **OpenJDK 21** (`/home/spark/tools/jdk-21`) or system OpenJDK 17 (`/usr/bin/java`).
- Android SDK: `/home/spark/tools/android-sdk` (`build-tools/35.0.0`, `platforms/android-36`, `platform-tools`, `cmdline-tools`).
- Debug Keystore: `/home/spark/.android/debug.keystore`.
- Target ABI: `arm64-v8a` (default for modern Android devices; add `armeabi-v7a` only if explicitly requested).

### 8. Verification Discipline & Minimal Blast Radius
- Surgical edits only: touch ONLY lines strictly required for the task. Never reformat or refactor untouched code.
- After every code or scene change, run Godot headless validation (`godot --headless --path trailbound_android --quit`) to verify zero parse, resource, or autoload errors before committing.
- After every APK build, verify the output file exists, is non-empty, and passes `apksigner verify` before delivering it.
- Zero Polling Loops: Never poll progress, loop, or sleep on background tasks/builds. Stop tools and await reactive notifications.
