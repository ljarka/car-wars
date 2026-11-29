# GitHub Actions CI/CD, Signed Releases & Obtainium Distribution

**Car Wars** uses the exact same release and phone-update workflow proven in
[Picfort](https://github.com/ljarka/Picfort): pushing a `v*` git tag builds a signed Android APK in
GitHub Actions, publishes a GitHub Release with generated release notes, and lets **Obtainium** on
every test/player phone install and update the game in 1 tap without losing local settings, stats,
or `user://tuning_overrides.json`.

## 1. GitHub Actions Workflows (`.github/workflows/`)

### 1.1 Continuous Integration (`ci.yml` — every push & pull request)
Runs on `ubuntu-latest`:
1. Installs JDK 21 (Temurin), Android SDK command-line tools, and Godot 4 CLI + export templates (cached via `actions/cache`).
2. Runs `./scripts/verify.sh`:
   - `scripts/check-boundaries.sh` (file-size caps, zero `.tscn` blobs, strict subsystem boundaries, EN/PL CSV keys).
   - `godot --headless` static type check & `run_tests.gd` unit/physics/combat/multiplayer suite.
   - `./gradlew -p android-plugin test assembleDebug`.
   - Headless debug APK export check (`build/car-wars-debug.apk`), uploaded as a CI run artifact.

### 1.2 Signed Release for Obtainium (`release.yml` — triggered on `tags: ["v*"]`)
Modeled directly on `Picfort/.github/workflows/release.yml`:

1. **Trigger:** Pushing any tag matching `v*` (e.g. `v0.1.0` for early driving/tuning milestones, `v1.0.0` for MVP).
2. **Signing Keystore from GitHub Secrets:**
   Decodes `CARWARS_KEYSTORE_BASE64` into `$RUNNER_TEMP/release.jks` and passes Godot 4's official
   CLI release signing environment variables (never written to git):
   - `GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$RUNNER_TEMP/release.jks"`
   - `GODOT_ANDROID_KEYSTORE_RELEASE_USER="${{ secrets.CARWARS_KEY_ALIAS }}"`
   - `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${{ secrets.CARWARS_KEYSTORE_PASSWORD }}"`
3. **Monotonic Version Code & Tag Name (Obtainium Compatibility):**
   - `version/name = "${GITHUB_REF_NAME}"` (e.g. `v0.1.0`)
   - `version/code = "${GITHUB_RUN_NUMBER}0"` (always strictly increasing across builds, guaranteeing
     Android & Obtainium allow in-place upgrades without uninstalling!).
4. **Build & Export:**
   - Runs `./scripts/verify.sh --quick` + `./gradlew -p android-plugin test assembleRelease`.
   - Runs `godot --headless --path game --export-release "Android" "car-wars-${GITHUB_REF_NAME}.apk"`.
   - Produces **one single signed APK asset** named `car-wars-vX.Y.Z.apk` (`arm64-v8a` + `x86_64`)
     so Obtainium picks it up unambiguously with zero custom regex needed.
5. **Automated Release Notes & Publish:**
   - Collects commits since the previous `v*` tag (`feat:` → `## ✨ New`, `fix:` → `## 🐛 Fixed`),
     appends the Obtainium update note, and runs `gh release create "$GITHUB_REF_NAME" "car-wars-${GITHUB_REF_NAME}.apk"`.

## 2. One-Time Signing Secrets Setup (Owner, ~60 seconds)

Generate a dedicated release keystore locally (keep a backup in your password manager, **never** in git)
and upload the 4 repository secrets to `ljarka/car-wars`:

```bash
keytool -genkeypair -v -keystore carwars-release.jks -keyalg RSA -keysize 2048 -validity 10000 \
  -alias carwars -dname "CN=Car Wars, O=ljarka"

base64 -i carwars-release.jks | tr -d '\n' | gh secret set CARWARS_KEYSTORE_BASE64 -R ljarka/car-wars
gh secret set CARWARS_KEY_ALIAS -b "carwars" -R ljarka/car-wars
gh secret set CARWARS_KEYSTORE_PASSWORD -R ljarka/car-wars
gh secret set CARWARS_KEY_PASSWORD -R ljarka/car-wars
```

*(Note: Godot's `apksigner` uses the keystore password; keep `CARWARS_KEYSTORE_PASSWORD` and
`CARWARS_KEY_PASSWORD` identical when generating `carwars-release.jks` so Godot signs cleanly in one step.)*

## 3. Installing & Updating via Obtainium on Phones

1. Open **Obtainium** on each Android phone → **Add App**.
2. Paste the repository URL:
   ```text
   https://github.com/ljarka/car-wars
   ```
3. *(Optional during pre-MVP playtesting)* Enable **Include prereleases** if tagging `v0.1.0-alpha.1`.
4. Tap **Add** → **Install**.

Whenever a new `v*` tag is pushed (e.g. after merging your `COPY DIFF JSON` tuning tweaks or adding
a new arena), Obtainium notifies your phone and upgrades **in-place** in one tap — preserving your
nickname, match stats, and any active `TUNE` overrides!
