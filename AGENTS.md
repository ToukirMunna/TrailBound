# AGENT MANDATES & CODING INVARIANTS

### 1. Discussion Gate
- Q&A/Discussion: NEVER edit project source files or run modifying commands. Chat first. Planning artifacts (`implementation_plan.md`, `walkthrough.md`) are permitted.
- Edit project code ONLY on explicit imperative instructions (e.g. "implement", "apply", "go ahead") or approved `implementation_plan.md`.
- Pre-existing Work Inviolability: Inspect `git status` before editing. NEVER reset, overwrite, stash, or discard pre-existing user changes.

### 2. Context Updates
- `ARCHITECTURE.md`: Update ONLY on structural changes (new autoloads, scene subsystems, addons like `Terrain3D`, export targets, or folder changes).
- `LOGS.md`: **DO NOT read `LOGS.md`** at the start of a conversation or before updating it. On EVERY implemented change or fix (never on pure Q&A/discussion), prepend a **strictly 2-line** entry at the top of `LOGS.md` (below `# Project Logs`) without reading the rest of the file:
  `[YYYY-MM-DD HH:MM AM/PM]`
  `<Summary of changes in a few sentences.>`

### 3. Git & GitHub Protocol
- Automatic Commits & Pushes: Automatically `git add`, `git commit`, and `git push` after completing an implemented change or fix (after updating `LOGS.md` so it is included in the commit). If no `origin` remote is configured yet, commit locally and remind the user.
- Author: `Toukir Munna <toukirahmhedmunna@gmail.com>`, default branch: `main`.

### 4. Architecture & Line Ceilings
- Max **50 lines** per GDScript function body (excluding signature).
- Max **250 lines** per `.gd` script file. Never exceed this limit.
- If a script or function approaches these limits, split cohesive responsibilities into child node components or helper scripts (e.g., `BikeSuspension`, `BikeTransmission`, `BikeWipeout`).
- Strict Layer Separation:
  - `scripts/bike/`, `scripts/world/`, `scripts/camera/`: Physics & world logic only. Zero direct HUD/UI node references; emit signals or read-only state structs/dictionaries.
  - `scripts/input/`: Unified input layer (Keyboard + Gamepad + Touch).
  - `scripts/ui/` & `scenes/ui/`: HUD & Touch UI only. Listen to signals/state; zero physics math.
  - `scripts/core/`: Autoloads, event bus, settings, and shared constants.

### 5. Zero Emojis
- Emojis are strictly banned in UI, code, scene labels, and comments. Use clean Godot `StyleBox` styling, vector shapes, or plain text.

### 6. Pinned Toolchain & Platform Invariants
- Engine: **Godot 4** (latest stable installed via `winget`).
- Renderer: **Compatibility (`gl_compatibility`)** for smooth PC + Web (HTML5/WebGL) + future mobile support.
- Display & Orientation: `1280x720` base viewport, `canvas_items` stretch mode, `expand` aspect, **locked to Landscape** (`handheld/orientation = landscape`).
- Addons: Zero third-party plugins in Tier 1. `Terrain3D` and Android export (`C:\Android\Sdk`) deferred to Tier 2+.

### 7. Verification Discipline & Minimal Blast Radius
- Surgical edits only: touch ONLY lines strictly required for the task. Never reformat or refactor untouched code.
- After every code or scene change, run Godot headless validation (`godot --headless --path . --quit`) to verify zero parse, resource, or autoload errors before committing.
- Zero Polling Loops: Never poll progress, loop, or sleep on background tasks/builds. Stop tools and await reactive notifications.
