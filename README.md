# Pomodrop

Pomodrop is a native macOS Pomodoro timer that lives as a notch-style floating island instead of a menu bar app.

## Run

```bash
./script/build_and_run.sh
```

The run script builds the SwiftPM product, stages `dist/Pomodrop.app`, and launches the bundled app with `LSUIElement=true` so it stays out of the Dock and menu bar.

## Release

Pomodrop uses the same SwiftPM-native release shape as CutBar: assemble a `.app`
bundle, package a drag-to-Applications DMG, then sign and notarize in full mode.

Dry-run the release packaging without Apple signing credentials:

```bash
RELEASE_MODE=package-only ./scripts/release.sh 0.1.0
```

Create a signed and notarized local release:

```bash
./scripts/release.sh 0.1.0
```

Full release mode expects a Developer ID Application certificate and a stored
notarytool profile named `Pomodrop` unless `NOTARY_PROFILE` is set. GitHub
releases are created by pushing a semver tag such as `v0.1.0`; the tag workflow
requires these repository secrets:

- `MACOS_CERT_P12_BASE64`
- `MACOS_CERT_PASSWORD`
- `APPLE_ID`
- `APPLE_APP_SPECIFIC_PASSWORD`
- `APPLE_TEAM_ID`
- optional `NOTARY_PROFILE`
- optional `SIGNING_IDENTITY`
