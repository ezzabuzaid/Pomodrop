#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Pomodrop"
BUNDLE_ID="com.pandora.Pomodrop"
MIN_SYSTEM_VERSION="14.0"
RELEASE_MODE="${RELEASE_MODE:-full}" # full | package-only
RELEASE_ARCHS="${RELEASE_ARCHS:-$(uname -m)}"
RELEASE_BUILD_BIN_PATH="${RELEASE_BUILD_BIN_PATH:-}"
TEAM_ID="${TEAM_ID:-WM5KTF36L4}"
NOTARY_PROFILE="${NOTARY_PROFILE:-Pomodrop}"
SIGNING_IDENTITY="${SIGNING_IDENTITY:-Developer ID Application: IZZIDDEN ABU-ZAID (${TEAM_ID})}"
VERSION="${1:-0.1.0}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGE_DIR="$ROOT_DIR"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
APP_FRAMEWORKS="$APP_CONTENTS/Frameworks"
APP_BINARY="$APP_MACOS/$APP_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"
ENTITLEMENTS="$DIST_DIR/$APP_NAME.entitlements"
APP_ZIP="$DIST_DIR/${APP_NAME}-${VERSION}.app.zip"
DMG_PATH="$DIST_DIR/${APP_NAME}-${VERSION}.dmg"

say() { printf "\n==> %s\n" "$*"; }

if [[ "$RELEASE_MODE" != "full" && "$RELEASE_MODE" != "package-only" ]]; then
  printf "Invalid RELEASE_MODE '%s'. Expected 'full' or 'package-only'.\n" "$RELEASE_MODE" >&2
  exit 1
fi

if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([-+][0-9A-Za-z.-]+)?$ ]]; then
  printf "Invalid version '%s'. Expected semver like 1.2.3 or 1.2.3-rc.1.\n" "$VERSION" >&2
  exit 1
fi

verify_embedded_rpath_frameworks() {
  local missing=0
  local dependency

  while IFS= read -r dependency; do
    [[ -z "$dependency" ]] && continue

    local framework_name
    framework_name="$(basename "${dependency%%/Versions/*}")"
    if [[ ! -d "$APP_FRAMEWORKS/$framework_name" ]]; then
      printf "Missing embedded framework for runtime dependency '%s' (expected at %s).\n" "$dependency" "$APP_FRAMEWORKS/$framework_name" >&2
      missing=1
    fi
  done < <(/usr/bin/otool -L "$APP_BINARY" | awk '/@rpath\/.*\.framework\// {print $1}')

  if [[ "$missing" -ne 0 ]]; then
    exit 1
  fi
}

verify_developer_id_signatures() {
  local failures=0
  local path

  while IFS= read -r -d '' path; do
    local description
    description="$(/usr/bin/file -b "$path" 2>/dev/null || true)"
    if [[ "$description" != *"Mach-O"* ]]; then
      continue
    fi

    local signing_info
    if ! signing_info="$(codesign -dvv "$path" 2>&1)"; then
      printf "Failed to inspect code signature for %s\n" "$path" >&2
      failures=1
      continue
    fi

    if ! grep -F "Authority=Developer ID Application:" <<<"$signing_info" >/dev/null; then
      printf "Missing Developer ID authority on %s\n" "$path" >&2
      failures=1
    fi

    if ! grep -F "Timestamp=" <<<"$signing_info" >/dev/null; then
      printf "Missing secure timestamp on %s\n" "$path" >&2
      failures=1
    fi
  done < <(find "$APP_BUNDLE" -type f -print0)

  if [[ "$failures" -ne 0 ]]; then
    exit 1
  fi
}

create_app_zip() {
  say "Creating app zip"
  rm -f "$APP_ZIP"
  ditto -c -k --keepParent "$APP_BUNDLE" "$APP_ZIP"
}

create_dmg() {
  local vol_name="$APP_NAME $VERSION"
  local staging_dir
  local mount_point
  local rw_dmg

  staging_dir="$(mktemp -d -t pomodrop-dmg)"
  mount_point="$(mktemp -d -t pomodrop-mount)"
  rw_dmg="$DIST_DIR/${APP_NAME}-${VERSION}.rw.dmg"

  cleanup_dmg() {
    if mount | grep -q " on $mount_point "; then
      hdiutil detach "$mount_point" -force >/dev/null 2>&1 || true
    fi
    rm -rf "$staging_dir" "$mount_point"
    rm -f "$rw_dmg"
  }
  trap cleanup_dmg EXIT

  cp -R "$APP_BUNDLE" "$staging_dir/"
  ln -s /Applications "$staging_dir/Applications"

  rm -f "$DMG_PATH" "$rw_dmg"
  hdiutil create -volname "$vol_name" \
    -srcfolder "$staging_dir" \
    -fs HFS+ -format UDRW \
    "$rw_dmg" >/dev/null

  hdiutil attach "$rw_dmg" -noautoopen -mountpoint "$mount_point" >/dev/null
  sync
  hdiutil detach "$mount_point" -force >/dev/null || hdiutil detach "$mount_point" >/dev/null

  say "Compressing DMG"
  hdiutil convert "$rw_dmg" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH" >/dev/null
  trap - EXIT
  cleanup_dmg
}

verify_dmg_contents() {
  local mount_point
  mount_point="$(mktemp -d -t pomodrop-verify-dmg)"

  cleanup_verify() {
    hdiutil detach "$mount_point" -force >/dev/null 2>&1 || true
    rm -rf "$mount_point" >/dev/null 2>&1 || true
  }
  trap cleanup_verify EXIT

  hdiutil attach "$DMG_PATH" -readonly -nobrowse -mountpoint "$mount_point" >/dev/null
  test -d "$mount_point/$APP_NAME.app"
  test -L "$mount_point/Applications"
  trap - EXIT
  cleanup_verify
}

cd "$ROOT_DIR"
pkill -x "$APP_NAME" >/dev/null 2>&1 || true

legacy_secrets=()
while IFS= read -r -d '' legacy_secret; do
  legacy_secrets+=("$legacy_secret")
done < <(
  find "$ROOT_DIR" -type f \
    \( -name "DeveloperID.key" -o -name "DeveloperID.p12" -o -name "*.p12" \) \
    -not -path "$ROOT_DIR/.build/*" \
    -not -path "$ROOT_DIR/.git/*" \
    -print0
)

if ((${#legacy_secrets[@]} > 0)); then
  printf "Refusing to run while sensitive signing material exists in repo tree:\n" >&2
  for legacy_secret in "${legacy_secrets[@]}"; do
    printf "  - %s\n" "$legacy_secret" >&2
  done
  printf "Import certificates into a keychain and delete exported key/p12 files first.\n" >&2
  exit 1
fi

if [[ "$RELEASE_MODE" == "full" ]]; then
  say "Validating notary profile '$NOTARY_PROFILE'"
  if ! notary_history_output="$(xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" 2>&1)"; then
    printf "Unable to validate notarytool profile '%s'.\n" "$NOTARY_PROFILE" >&2
    printf "notarytool output:\n%s\n" "$notary_history_output" >&2
    printf "If the profile is missing, run:\n" >&2
    printf "  xcrun notarytool store-credentials '%s' --apple-id <apple-id> --team-id '%s' --password <app-specific-password>\n" "$NOTARY_PROFILE" "$TEAM_ID" >&2
    exit 1
  fi

  say "Validating Developer ID identity"
  security find-identity -v -p codesigning | grep -F "$SIGNING_IDENTITY" >/dev/null
else
  say "Running in package-only mode (build + unsigned app/DMG validation, no signing/notarization)."
fi

if [[ -n "$RELEASE_BUILD_BIN_PATH" ]]; then
  BUILD_BIN_PATH="$RELEASE_BUILD_BIN_PATH"
  BUILD_BINARY="$BUILD_BIN_PATH/$APP_NAME"
  say "Using prebuilt binary from $BUILD_BIN_PATH"
  if [[ ! -x "$BUILD_BINARY" ]]; then
    printf "Expected executable %s does not exist when using RELEASE_BUILD_BIN_PATH.\n" "$BUILD_BINARY" >&2
    exit 1
  fi
else
  build_arch_args=()
  for arch in $RELEASE_ARCHS; do
    build_arch_args+=(--arch "$arch")
  done

  if [[ "${#build_arch_args[@]}" -eq 0 ]]; then
    printf "RELEASE_ARCHS resolved to zero architectures.\n" >&2
    exit 1
  fi

  say "Building Release (${RELEASE_ARCHS})"
  swift build -c release --disable-sandbox --package-path "$PACKAGE_DIR" --product "$APP_NAME" \
    "${build_arch_args[@]}"
  BUILD_BIN_PATH="$(
    swift build -c release --disable-sandbox --package-path "$PACKAGE_DIR" \
      "${build_arch_args[@]}" \
      --show-bin-path
  )"
  BUILD_BINARY="$BUILD_BIN_PATH/$APP_NAME"
fi

say "Assembling app bundle at $APP_BUNDLE"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_MACOS" "$APP_RESOURCES" "$APP_FRAMEWORKS"
cp "$BUILD_BINARY" "$APP_BINARY"
chmod +x "$APP_BINARY"

for framework in "$BUILD_BIN_PATH"/*.framework; do
  [ -d "$framework" ] || continue
  cp -R "$framework" "$APP_FRAMEWORKS/"
done

for bundle in "$BUILD_BIN_PATH"/*.bundle; do
  [ -d "$bundle" ] || continue
  bundle_name="$(basename "$bundle")"
  dest="$APP_RESOURCES/$bundle_name"
  rm -rf "$dest"

  if [[ -f "$bundle/Contents/Info.plist" ]]; then
    cp -R "$bundle" "$dest"
  else
    mkdir -p "$dest/Contents/Resources"
    cat >"$dest/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key>
  <string>${BUNDLE_ID}.resources</string>
  <key>CFBundleName</key>
  <string>${bundle_name%.bundle}</string>
  <key>CFBundlePackageType</key>
  <string>BNDL</string>
  <key>CFBundleShortVersionString</key>
  <string>$VERSION</string>
  <key>CFBundleVersion</key>
  <string>$VERSION</string>
</dict>
</plist>
PLIST
    for item in "$bundle"/*; do
      [ -e "$item" ] || continue
      cp -R "$item" "$dest/Contents/Resources/"
    done
  fi
done

verify_embedded_rpath_frameworks

cat >"$INFO_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>$VERSION</string>
  <key>CFBundleVersion</key>
  <string>$VERSION</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.productivity</string>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSSupportsAutomaticGraphicsSwitching</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSHumanReadableCopyright</key>
  <string>Copyright © $(date +%Y) Ezz Abu-Zaid</string>
</dict>
</plist>
PLIST

if [[ "$RELEASE_MODE" == "package-only" ]]; then
  create_app_zip
  say "Creating unsigned package-only DMG"
  create_dmg
  verify_dmg_contents
  say "Package-only build complete"
  ls -lh "$APP_ZIP" "$DMG_PATH"
  exit 0
fi

cat >"$ENTITLEMENTS" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>com.apple.security.app-sandbox</key>
  <false/>
  <key>com.apple.security.cs.allow-unsigned-executable-memory</key>
  <false/>
</dict>
</plist>
EOF

say "Signing nested frameworks"
for framework in "$APP_FRAMEWORKS"/*.framework; do
  [ -d "$framework" ] || continue
  codesign --force --deep --sign "$SIGNING_IDENTITY" --timestamp --options runtime "$framework"
done

say "Signing nested bundles"
for bundle in "$APP_RESOURCES"/*.bundle; do
  [ -d "$bundle" ] || continue
  codesign --force --sign "$SIGNING_IDENTITY" --timestamp --options runtime "$bundle"
done

say "Signing app bundle (hardened runtime, timestamp)"
codesign --force --sign "$SIGNING_IDENTITY" \
  --entitlements "$ENTITLEMENTS" \
  --options runtime --timestamp \
  "$APP_BUNDLE"

say "Verifying app signature"
verify_developer_id_signatures
codesign --verify --strict --deep --verbose=2 "$APP_BUNDLE"
spctl -a -vvv --type execute "$APP_BUNDLE" || true

create_app_zip

say "Submitting app.zip to Apple for notarization"
xcrun notarytool submit "$APP_ZIP" \
  --keychain-profile "$NOTARY_PROFILE" \
  --wait

say "Stapling notarization ticket to .app"
xcrun stapler staple "$APP_BUNDLE"
xcrun stapler validate "$APP_BUNDLE"

say "Recreating app zip from stapled app"
create_app_zip

say "Creating DMG from stapled app"
create_dmg

say "Signing DMG"
codesign --force --sign "$SIGNING_IDENTITY" --timestamp "$DMG_PATH"

say "Submitting DMG for notarization"
xcrun notarytool submit "$DMG_PATH" \
  --keychain-profile "$NOTARY_PROFILE" \
  --wait

say "Stapling ticket to DMG"
xcrun stapler staple "$DMG_PATH"
xcrun stapler validate "$DMG_PATH"

say "Final verification"
verify_dmg_contents
spctl -a -vvv --type execute "$APP_BUNDLE"

say "Done"
ls -lh "$APP_ZIP" "$DMG_PATH"
