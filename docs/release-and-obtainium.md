# GitHub Actions CI/CD, Signed Releases & Obtainium Distribution

**Car Wars** uses the same release and phone-update workflow proven in
[Picfort](https://github.com/ljarka/Picfort): starting a release (a button on GitHub, or a
pushed `v*` git tag) builds a signed Android APK in
GitHub Actions, publishes a GitHub Release with generated release notes, and lets **Obtainium** on
every test/player phone install and update the game in 1 tap without losing local settings, stats,
or `user://tuning_overrides.json` (ADR 0010).

## 1. Shared Android Build Environment (`scripts/android-env.sh`)

Used by `verify.sh` locally and by both workflows (ADR 0014). Idempotent:
1. Installs the pinned editor with `scripts/install-godot.sh` if missing (official release zip for
   `.godot-version`; Homebrew cannot hold a pin), checks `godot --version` against
   `.godot-version`, and ensures the matching **export templates** are installed (CI downloads the
   `.tpz` for that exact version and caches it).
2. Runs `godot --headless --path game --install-android-build-template` if `game/android/build/`
   is missing (it is gitignored), then installs with `sdkmanager` exactly the
   `platforms;android-<compileSdk>`, `build-tools;<buildTools>` and `ndk;<ndkVersion>` named in the
   template's `config.gradle`, and checks that `JAVA_HOME` is the JDK major version the template
   declares (`javaVersion`; 17 for Godot 4.5).
3. Writes Godot's editor settings file with `export/android/android_sdk_path` and
   `export/android/java_sdk_path` (from `ANDROID_HOME` / `JAVA_HOME`) — never relies on auto-detection.
4. Creates a debug keystore if missing (`keytool`, alias `androiddebugkey`, password `android`) and
   exports `GODOT_ANDROID_KEYSTORE_DEBUG_PATH/USER/PASSWORD`. In CI the keystore is restored from
   the optional secret `CARWARS_DEBUG_KEYSTORE_BASE64`, so CI debug APKs keep one signature and can
   update each other on the phone.

## 2. GitHub Actions Workflows (`.github/workflows/`)

### 2.1 Continuous Integration (`ci.yml` — every push & pull request)
Runs on `ubuntu-latest`:
1. Checks out with `fetch-depth: 0`, installs the template's JDK (Temurin; 17 for Godot 4.5),
   Android SDK command-line tools, and the pinned Godot CLI + export templates (cached via
   `actions/cache` keyed by `.godot-version`), then `scripts/android-env.sh`.
2. Runs the **full** `./scripts/verify.sh`:
   - `scripts/check-boundaries.sh` (file-size caps, blob rule, subsystem boundaries, EN/PL CSV keys).
   - `godot --headless` import, all-scripts + all-scenes load check, `tests/unit` + `tests/sim`
     (scene runner, `--fixed-fps 60`) + `tests/net_real` (wall clock, real sockets).
   - `./gradlew -p android-plugin test assembleDebug assembleRelease`.
   - Headless debug APK export (`Android Debug` preset → `build/car-wars-debug.apk`) + merged-manifest checks.
3. Uploads `car-wars-debug.apk` as a run artifact (package `io.carwars.game.debug`, "Car Wars DEV" —
   installs **next to** the Obtainium release instead of colliding with it).

### 2.2 Signed Release for Obtainium (`release.yml` — "Run workflow" or `tags: ["v*"]`)
1. **Trigger, either of:**
   - **From a browser, also on a phone:** open
     [Actions → Release](https://github.com/ljarka/car-wars/actions/workflows/release.yml), tap
     **Run workflow**, keep branch `main`, type the version (`v1.16.0`) and confirm. It releases the
     newest `main`. The tag is created together with the release as the last step, so a failed run
     leaves nothing behind and can be started again. A version whose tag exists is refused.
   - **From a computer:** pushing the tag.

   The version is `vMAJOR.MINOR.PATCH` or `vMAJOR.MINOR.PATCH-PRE.N` (e.g. `v0.1.0`,
   `v0.2.0-beta.1`); any other format fails the workflow.
2. **Same environment + full `./scripts/verify.sh`** (a release can never skip sim tests). The
   workflow declares `permissions: contents: write`, checks out with `fetch-depth: 0` (tags and
   history for the notes and the version-code check) and passes `GH_TOKEN: ${{ github.token }}` to
   every `gh` call. Only the owner starts releases.
3. **Signing keystore from GitHub Secrets:** decodes `CARWARS_KEYSTORE_BASE64` into
   `$RUNNER_TEMP/release.jks` and exports Godot's CLI signing variables (never written to git):
   - `GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$RUNNER_TEMP/release.jks"`
   - `GODOT_ANDROID_KEYSTORE_RELEASE_USER="${{ secrets.CARWARS_KEY_ALIAS }}"`
   - `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${{ secrets.CARWARS_KEYSTORE_PASSWORD }}"`
4. **Version from the tag (`scripts/release-version.sh`, unit-tested by `verify.sh`):**
   - `version/name = MAJOR.MINOR.PATCH[-(alpha|beta|rc).N]` (no leading `v`; Obtainium strips the `v` of the tag).
   - `version/code = MAJOR*1000000 + MINOR*10000 + PATCH*100 + channel_offset`, where `channel_offset`
     is `N` for `alpha`, `30 + N` for `beta`, `60 + N` for `rc` (`N ∈ 1..29`), and `99` for finals
     — e.g. `v0.1.0-alpha.1` → `10001`, `v0.1.0-beta.1` → `10031`, `v0.1.0-rc.1` → `10061`,
     `v0.1.0` → `10099`, `v0.2.0` → `20099`.
   - Fails if the code is not greater than the **highest** code among published releases
     (`gh release list` + same formula; handles `0` prior releases cleanly), so Android and
     Obtainium always accept the upgrade.
   - Deterministic and reproducible locally; independent of workflow run numbers.
5. **Build & export (`scripts/export-release-apk.sh`):** writes name/code into `export_presets.cfg`
   for the export and restores it via `trap` (no committed diff; release keystore fields in
   `export_presets.cfg` stay empty so `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars always take
   effect), builds the plugin release `.aar`, runs
   `godot --headless --path game --export-release "Android" "build/car-wars-${RELEASE_TAG}.apk"`
   and verifies the signature with `apksigner verify`.
   Produces **one single signed APK asset** `car-wars-vX.Y.Z.apk` (`arm64-v8a` + `x86_64`).
6. **Release notes & publish:** commits since the previous `v*` tag (`feat:` → `## ✨ New`,
   `fix:` → `## 🐛 Fixed`), plus `.github/release-upgrade-guide.md`;
   `gh release create "$RELEASE_TAG" build/car-wars-${RELEASE_TAG}.apk --target <built commit>` with
   `--prerelease` when the tag contains `-`.

## 3. One-Time Signing Secrets Setup (Owner, ~60 seconds)

Generate a dedicated release keystore locally (keep a backup in your password manager, **never** in
git — losing it means every phone must uninstall and lose its data) and upload the **3** secrets:

```bash
keytool -genkeypair -v -keystore carwars-release.jks -storetype PKCS12 -keyalg RSA -keysize 2048 \
  -validity 10000 -alias carwars -dname "CN=Car Wars"

base64 -i carwars-release.jks | tr -d '\n' | gh secret set CARWARS_KEYSTORE_BASE64 -R ljarka/car-wars
gh secret set CARWARS_KEY_ALIAS -b "carwars" -R ljarka/car-wars
gh secret set CARWARS_KEYSTORE_PASSWORD -R ljarka/car-wars
```

*(PKCS12 keystores use the same password for the store and the key, which is what Godot's single
`GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` expects.)*

## 4. Installing & Updating via Obtainium on Phones

1. Open **Obtainium** on each Android phone → **Add App**.
2. Paste the repository URL:
   ```text
   https://github.com/ljarka/car-wars
   ```
3. *(Pre-MVP playtesting)* Enable **Include prereleases** if testing `-alpha.N` / `-beta.N` tags.
4. Tap **Add** → **Install**.

Whenever a new release is published, Obtainium notifies the phone and upgrades **in place** in one tap —
preserving nickname, match stats, and active `TUNE` overrides.

**Never** install a CI/local debug APK expecting it to replace the release: it is a separate app
(`io.carwars.game.debug`) with separate data. A build signed with a different key cannot upgrade the
release; Android would require an uninstall (data loss).
