# T-003 — GitHub Actions `ci.yml` + Signed `release.yml` for **Obtainium**

- **Status:** done (2026-11-30) — live tag check `waiting for owner: keystore secrets`
- **Read first (context budget):** [docs/release-and-obtainium.md](../release-and-obtainium.md), [ADR 0010](../decisions/0010-github-actions-releases-and-obtainium.md), `scripts/verify.sh`, `scripts/android-env.sh`, `game/export_presets.cfg`
- **Touch ONLY:** `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `.github/release-upgrade-guide.md`, `scripts/export-release-apk.sh`, `scripts/release-version.sh`, `scripts/verify.sh` (call release-version self-test), `game/export_presets.cfg` (release preset: `compress_native_libraries`)

## Goal
*Picfort*-style CI + signed GitHub Releases from Phase 0, so every `v*` tag produces a signed
`car-wars-vX.Y.Z.apk` that Obtainium installs and upgrades in place.

## Requirements
1. `ci.yml` (`ubuntu-latest`): checkout with `fetch-depth: 0`, the template's JDK (recorded in
   `android-plugin/AGENTS.md`), Android SDK cmdline tools, pinned Godot via
   `scripts/install-godot.sh` + templates (cache keyed by `.godot-version`), Gradle cache,
   `scripts/android-env.sh`, **full** `./scripts/verify.sh`, upload `build/car-wars-debug.apk`
   artifact. Debug keystore restored from the optional secret `CARWARS_DEBUG_KEYSTORE_BASE64`
   (ADR 0010 item 7).
2. `scripts/release-version.sh <tag>` → prints `name` and `code` per ADR 0010 (`alpha` = `N`,
   `beta` = `30+N`, `rc` = `60+N`, final = `99`, `N ∈ 1..29`); rejects malformed tags; `--self-test`
   covers `v0.1.0-alpha.1 → 10001`, `v0.1.0-beta.1 → 10031`, `v0.1.0-rc.1 → 10061`, `v0.1.0 → 10099`,
   `v1.2.3 → 1020399`, strict `alpha < beta < rc < final` ordering, and invalid tags.
   `verify.sh --quick` runs the self-test.
3. `scripts/export-release-apk.sh`: computes name/code, refuses a code `≤` the **highest** code
   among published releases (`gh release list`, cleanly handling `0` prior releases), sets them in
   `export_presets.cfg` for the export and restores via `trap` (no committed diff), builds the
   release AAR, exports with `GODOT_ANDROID_KEYSTORE_RELEASE_*`, verifies with
   `apksigner verify --print-certs`.
4. `release.yml` (`tags: ["v*"]`, `permissions: contents: write`, `fetch-depth: 0`,
   `GH_TOKEN: ${{ github.token }}` for `gh`): same setup + full `verify.sh`, decode `CARWARS_KEYSTORE_BASE64` to
   `$RUNNER_TEMP/release.jks`, build, release notes (`feat:` / `fix:` since previous tag +
   upgrade guide), `gh release create` with `--prerelease` for tags containing `-`.
5. Validate both workflows with `actionlint`.

## Done when
- `./scripts/verify.sh` passes locally, `actionlint` is clean, and `ci.yml` is green on GitHub.
  *(If the 3 `CARWARS_*` secrets are not set yet: mark only the live tag check
  `waiting for owner: keystore secrets` and continue to T-004.)*

## Hand-off notes (2026-11-30)
- Local dry run with a throw-away PKCS12 key: `export-release-apk.sh v0.1.0-alpha.1 --no-remote-check`
  → signed APK, `versionCode 10001`, `versionName 0.1.0-alpha.1`, manifest OK, launched on the
  API 37 emulator. `export_presets.cfg` is restored afterwards (no diff).
- Release preset compresses native libraries: APK `149 MB → 52 MB` (the two `libgodot_android.so`
  are ~70 MB each uncompressed). The debug preset stays uncompressed (faster local installs).
- `actionlint` runs as a CI job (`docker://rhysd/actionlint`); a downloaded local binary was not
  allowed in the agent sandbox (`brew install actionlint` for local runs).
- `ci.yml` green on GitHub (run `46323835597`, verify 3 min 20 s; spike numbers identical to
  macOS arm64). The first CI run caught a clean-clone bug: `*.translation` were gitignored but
  loaded by `project.godot` before the first import → now committed (`check-boundaries.sh`).
- **Waiting for owner:** the 3 release secrets (docs/release-and-obtainium.md §3), optional
  `CARWARS_DEBUG_KEYSTORE_BASE64`, then the first tag (`v0.1.0-alpha.1` after T-007a).
