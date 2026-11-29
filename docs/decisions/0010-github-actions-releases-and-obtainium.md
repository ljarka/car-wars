# 0010 — GitHub Actions Signed Releases & Obtainium Distribution (Like Picfort)

- Status: Accepted
- Date: 2026-11-29

## Context

The owner distributes and updates personal Android apps (including *Picfort*) via **GitHub Actions
signed GitHub Releases + Obtainium** on Android phones. Because the owner will actively playtest and
tune **Car Wars** on physical phones throughout development (using the in-game `TUNE` panel and
`COPY FOR AI`), this release pipeline must be set up right at the start of the project (Phase 0),
not postponed to the end.

## Decision

1. Mirror *Picfort*'s `.github/workflows/ci.yml` and `.github/workflows/release.yml` from Phase 0 (`T-003`):
   - Every push/PR runs `./scripts/verify.sh` in `ci.yml`.
   - Every `v*` tag triggers `release.yml`, decoding `CARWARS_KEYSTORE_BASE64` + credentials from
     GitHub Secrets into `$RUNNER_TEMP/release.jks`, injecting `version/name = ${GITHUB_REF_NAME}`
     and monotonically increasing `version/code = ${GITHUB_RUN_NUMBER}0`, building the release
     Kotlin Nearby plugin `.aar`, and exporting a single signed `car-wars-${GITHUB_REF_NAME}.apk`
     to GitHub Releases with auto-generated `✨ New` / `🐛 Fixed` notes ([docs/release-and-obtainium.md](../release-and-obtainium.md)).
2. Use Conventional Commit prefixes (`feat: T-XXX ...`, `fix: T-XXX ...`, `docs: ...`) so release
   notes stay clean and automatic.
3. Ship early tagged builds (`v0.1.0`, `v0.2.0`, …) after playable phases so the owner installs via
   **Obtainium** once (`https://github.com/ljarka/car-wars`) and updates in 1 tap for every playtest.

## Consequences

- Zero manual USB sideloading needed for phone playtesting once Obtainium is pointed at the repo.
- Consistent release signing key across all tags preserves `user://profile.json` and
  `user://tuning_overrides.json` across upgrades.

## How to verify it still holds

- `ci.yml` passes on `main`; pushing `v0.1.0` produces a signed `car-wars-v0.1.0.apk` asset on
  GitHub Releases installable and upgradable via Obtainium.
