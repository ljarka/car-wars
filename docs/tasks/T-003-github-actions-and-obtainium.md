# T-003 — GitHub Actions `ci.yml` + Signed `release.yml` for **Obtainium**

- **Status:** queued (after T-002)
- **Read first (context budget):** [docs/release-and-obtainium.md](../release-and-obtainium.md), [ADR 0010](../decisions/0010-github-actions-releases-and-obtainium.md), `scripts/verify.sh`, `game/export_presets.cfg`
- **Touch ONLY:** `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `.github/release-upgrade-guide.md`, `scripts/export-release-apk.sh`

## Goal
Set up the *Picfort*-style GitHub Actions CI + signed GitHub Releases workflow right in Phase 0 so
every `v*` milestone tag builds a signed `car-wars-vX.Y.Z.apk` installable and upgradable in 1 tap
via **Obtainium** on the owner's phones.

## Requirements
1. `.github/workflows/ci.yml`: caches Godot 4 + export templates + Gradle on `ubuntu-latest`, runs `./scripts/verify.sh`, and uploads `car-wars-debug.apk` run artifact.
2. `scripts/export-release-apk.sh`: injects `version/name` (`$GITHUB_REF_NAME`) and monotonic `version/code` (`${GITHUB_RUN_NUMBER}0`), builds `android-plugin` release `.aar`, and runs `godot --headless --path game --export-release "Android" "car-wars-${VERSION}.apk"` using `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars.
3. `.github/workflows/release.yml`: triggers on `tags: ["v*"]`, decodes `CARWARS_KEYSTORE_BASE64` to `$RUNNER_TEMP/release.jks`, builds signed APK, generates `## ✨ New` / `## 🐛 Fixed` release notes + `.github/release-upgrade-guide.md`, and publishes via `gh release create`.

## Done when
- `./scripts/verify.sh` passes locally and workflow YAML syntax is validated (`actionlint` / dry-run check). *(If `CARWARS_KEYSTORE_*` secrets are not yet set on GitHub, mark only the live tag check `waiting for owner: keystore secrets` and continue to T-004).*
