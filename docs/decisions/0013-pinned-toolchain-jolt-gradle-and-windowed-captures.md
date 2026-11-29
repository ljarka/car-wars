# 0013 — Pinned Godot Version, Jolt Physics, Android Gradle Build & Windowed Screenshot Capture

- Status: Accepted (amends 0001, 0006, 0007; plugin packaging details in 0014)
- Date: 2026-11-29

## Context

"Godot 4.3+ / 4.4" is ambiguous and outdated; different agents or CI runners could use different
engine versions, which changes physics, import output, and export templates. Godot Android
plugins v2 (AAR) only work with the **Gradle build** export, which also determines which
`targetSdk`/`compileSdk` are realistic. `godot --headless` uses a dummy renderer, so it cannot
produce real screenshots (ADR 0007).

## Decision

1. **Pin one exact stable Godot 4.x version** (≥ 4.5) in `.godot-version`; `verify.sh` and CI fail
   on mismatch. Upgrades happen only in a dedicated task (+ ADR), which also updates the export
   templates, the Android build template, and the plugin's build versions (ADR 0014).
2. **Jolt Physics** (`physics/3d/physics_engine = "Jolt Physics"`) for all 3D physics, plus
   `physics/common/physics_interpolation = true` (ADR 0002).
3. Android export uses the **Gradle build template** (`--install-android-build-template`);
   `minSdk 26`, `targetSdk 36` if the pinned template supports it (else the template default),
   `compileSdk` = template default — recorded in tech-stack by T-002.
4. **Screenshots** are captured by running Godot **windowed** (macOS locally); CI capture, if ever
   added, uses a virtual display + software Vulkan. All other tests stay `--headless`.
5. Long simulations (bot matches, loopback matches) run faster than real time with
   `--fixed-fps 60` (each frame advances exactly `1/60 s`) and no vsync (ADR 0006).

## Consequences

- Reproducible builds across agents/CI; physics tuning stays valid.
- Slightly longer APK builds (Gradle) — acceptable, `--quick` skips them.

## How to verify it still holds

- `./scripts/verify.sh` checks `godot --version` against `.godot-version` and that `project.godot`
  selects Jolt and physics interpolation; full mode exports the APK through the Gradle build.
