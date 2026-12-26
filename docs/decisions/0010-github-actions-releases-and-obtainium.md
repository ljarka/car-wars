# 0010 — GitHub Actions Signed Releases & Obtainium Distribution (Like Picfort)

- Status: Accepted (revised 2026-11-29 after pre-T-001 audit: semver version code, debug package, full verify; 2026-12-26: manual start from the browser)
- Date: 2026-11-29

## Context

The owner distributes personal Android apps (including *Picfort*) via **GitHub Actions signed GitHub
Releases + Obtainium**. Because the owner playtests and tunes on phones throughout development, the
pipeline must exist from Phase 0. Upgrades must never require uninstalling (that would wipe
`user://profile.json` and `user://tuning_overrides.json`).

## Decision

1. `.github/workflows/ci.yml` runs the **full** `./scripts/verify.sh` on every push/PR.
2. `.github/workflows/release.yml` on tags `v*`, or started by hand on `main` with a version
   (`workflow_dispatch`, so the owner can release from a phone; the tag is created with the release):
   - runs the full `./scripts/verify.sh` (a release can never skip sim tests);
   - decodes `CARWARS_KEYSTORE_BASE64` into `$RUNNER_TEMP/release.jks` and exports via
     `GODOT_ANDROID_KEYSTORE_RELEASE_PATH/USER/PASSWORD` (3 secrets total; PKCS12 keystores use one
     password for store and key);
   - **version from the tag** (`vMAJOR.MINOR.PATCH[-(alpha|beta|rc).N]`, anything else fails):
     `version/name = MAJOR.MINOR.PATCH[-(alpha|beta|rc).N]` (no `v`),
     `version/code = MAJOR*1000000 + MINOR*10000 + PATCH*100 + channel_offset`, where
     `channel_offset` is `N` for `alpha`, `30 + N` for `beta`, `60 + N` for `rc` (`N ∈ 1..29`), and
     `99` for finals — guaranteeing `alpha.N < beta.N < rc.N < final`. The script also fails if the
     code is not greater than the newest published release's code (handling `0` prior releases cleanly).
     Deterministic, reproducible locally, independent of workflow run numbers;
   - publishes exactly one asset `car-wars-<tag>.apk` with `gh release create`, adding `--prerelease`
     for tags containing `-`.
3. **Two export presets:** `Android` (release, package `io.carwars.game`, name "Car Wars") and
   `Android Debug` (package `io.carwars.game.debug`, name "Car Wars DEV"). Debug APKs (CI artifacts,
   local) install **side by side** with the Obtainium release instead of colliding on signature.
4. Conventional Commit prefixes (`feat: T-XXX …`, `fix: T-XXX …`, `docs: …`) feed release notes.
5. Tagged playtest builds after each phase (`v0.1.0`, `v0.2.0`, …). **Only the owner pushes tags
   or starts a release** (or asks an agent to); a brief saying "tag vX" means "report: ready to tag vX".
6. **Workflow plumbing:** `release.yml` declares `permissions: contents: write` and passes
   `GH_TOKEN: ${{ github.token }}` to every `gh` call; both workflows check out with
   `fetch-depth: 0` (release notes and the version-code check need tags and history). The
   "newest published release" check compares against the **maximum** existing version code.
7. **Stable debug signature:** CI restores one debug keystore from the secret
   `CARWARS_DEBUG_KEYSTORE_BASE64` when present (else generates a throw-away one), so successive
   CI debug APKs can update each other on the phone.

## Consequences

- Zero USB sideloading once Obtainium points at the repo; upgrades in place, data preserved.
- A lost keystore = users must reinstall; the owner keeps a backup in a password manager.

## How to verify it still holds

- `scripts/release-version.sh` has unit cases (run by `verify.sh`) for tag → name/code, including
  prerelease < final ordering and rejection of malformed tags.
- Pushing `v0.1.0` produces a signed `car-wars-v0.1.0.apk` that Obtainium installs and later upgrades.
