#!/usr/bin/env bash
# EditForth release helper (ROADMAP §1 v1).
# Public domain.
#
# Usage:
#   ./scripts/release.sh validate
#   ./scripts/release.sh emit-smoke
#   ./scripts/release.sh bump <marketing> <build> [--stamp "Mon D, YYYY h:mm AM/PM"]
#   ./scripts/release.sh archive
#   ./scripts/release.sh dmg [--force] [--out /tmp/test.dmg]
#   ./scripts/release.sh prep <marketing> <build> [--stamp "..."] [--force]
#
# Never trashes old DMGs, never git commit/push, never gh release create.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/release-common.sh
source "$SCRIPT_DIR/lib/release-common.sh"

usage() {
  cat <<EOF
EditForth release helper

  validate              ANS-VALIDATE + Hayes against EditForth.app
  emit-smoke            EMIT Sample/VED64.fth; require VED64.app
  bump <ver> <build>    Version stamps (+ optional --stamp)
  archive               Archive the EditForth scheme; stage EditForth.app
  dmg [--force]         Build a notarized Releases/EditForth-<ver>-macOS.dmg
  prep <ver> <build>    bump → archive → validate → emit-smoke → dmg

Options:
  --stamp "..."         Banner date/time for bump/prep
  --force               Overwrite same-version DMG if present
  --out PATH            Write DMG to PATH instead of Releases/
  --skip-validate       prep: skip ANS/Hayes (debug only)
  --skip-emit           prep: skip VED64 emit smoke
  -h, --help            This help

Does NOT trash old DMGs, commit, push, or create GitHub releases.
EOF
}

cmd_validate() {
  local ans_log="$LOG_DIR/ans-validate.txt"
  local hayes_log="$LOG_DIR/hayes.txt"
  local app
  app=$(resolve_forth_app)
  note "Using $app"
  note "=== ANS-VALIDATE ==="
  run_agent "$ans_log" -e 'FROMLIB FLOAD Testing/ANSValidate/ANS-VALIDATE.fth'
  check_ans_validate "$ans_log"
  note "=== Hayes ==="
  run_agent "$hayes_log" -e 'FROMLIB FLOAD Testing/HayesTest/HayesTest.fth'
  check_hayes "$hayes_log"
  note "=== dbg-span ==="
  local span_log="$LOG_DIR/dbg-span.txt"
  run_agent "$span_log" -e 'FROMLIB FLOAD Testing/DbgSpan/span-check.fth'
  check_dbg_span "$span_log"
  ok "validate complete"
}

cmd_emit_smoke() {
  local log="$LOG_DIR/emit-ved64.txt"
  local app
  app=$(resolve_forth_app)
  note "Using $app"
  mkdir -p "$DOCUMENTS_EDITFORTH/Library/Sample"
  # Prefer the user Library Sample (writable). Fall back to copying from the app bundle.
  local sample="$DOCUMENTS_EDITFORTH/Library/Sample/VED64.fth"
  if [[ ! -f "$sample" ]]; then
    local bundled="$app/Contents/Resources/Library/Sample/VED64.fth"
    [[ -f "$bundled" ]] || die "missing Sample/VED64.fth in app and Documents"
    cp "$bundled" "$sample"
  fi
  local outdir="$DOCUMENTS_EDITFORTH/Library/Sample/VED64"
  rm -rf "$outdir"
  note "=== EMIT VED64 ==="
  # INCLUDE then EMIT-AUTO-FILE → <source-dir>/VED64/{VED64.app,.img,.emit.log}
  run_agent "$log" \
    --cwd "$DOCUMENTS_EDITFORTH" \
    -e "EMIT-FLAGS-RESET ANEW VED64_MODULE S\" $sample\" INCLUDED S\" $sample\" EMIT-AUTO-FILE"
  check_emit_ved64 "$log"
  ok "emit-smoke complete"
}

# --- bump -----------------------------------------------------------------

replace_all() {
  local file="$1" old="$2" new="$3"
  [[ -f "$file" ]] || die "missing $file"
  if grep -qF "$old" "$file"; then
    # portable in-place: write temp
    local tmp
    tmp=$(mktemp)
    # Escape for sed - use perl for literal replace
    perl -pe 'BEGIN { $o=shift; $n=shift } s/\Q$o\E/$n/g' "$old" "$new" <"$file" >"$tmp"
    mv "$tmp" "$file"
  fi
}

cmd_bump() {
  local ver="${1:-}" build="${2:-}"
  shift 2 || true
  local stamp=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --stamp) stamp="${2:-}"; shift 2 ;;
      *) die "bump: unknown arg $1" ;;
    esac
  done
  [[ -n "$ver" && -n "$build" ]] || die "usage: bump <marketing> <build> [--stamp \"...\"]"
  if [[ -z "$stamp" ]]; then
    stamp=$(date '+%b %-d, %Y %-I:%M %p')
  fi
  local old_ver old_build
  old_ver=$(read_marketing_version)
  old_build=$(read_build_number)
  note "bump $old_ver/$old_build → $ver/$build"
  note "stamp: $stamp"

  # pbxproj — all MARKETING_VERSION / CURRENT_PROJECT_VERSION
  perl -i -pe "s/MARKETING_VERSION = [^;]+;/MARKETING_VERSION = $ver;/g" \
    "$ROOT/EditForth.xcodeproj/project.pbxproj"
  perl -i -pe "s/CURRENT_PROJECT_VERSION = [^;]+;/CURRENT_PROJECT_VERSION = $build;/g" \
    "$ROOT/EditForth.xcodeproj/project.pbxproj"

  # Forth Info.plist
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $ver" "$ROOT/Forth/Info.plist"
  /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $build" "$ROOT/Forth/Info.plist"

  # Banners
  perl -i -pe "s/static let stamp = \".*\"/static let stamp = \"$stamp\"/" \
    "$ROOT/Editor/EditForthConsoleBanner.swift"
  # Fallback version string in banner enum
  perl -i -pe "s/\\?\\? \"[0-9.]+\"/?? \"$ver\"/" \
    "$ROOT/Editor/EditForthConsoleBanner.swift" || true
  perl -i -pe "s/=== 64Forth [0-9.]+ === .* ===/=== 64Forth $ver === $stamp ===/" \
    "$ROOT/Forth/App/ConsoleView.swift"

  # Docs — Current line + light README/DESIGN/Agent-channel version mentions
  if [[ -f "$ROOT/Forth/Resources/Docs/STATUS.md" ]]; then
    perl -i -pe "s/^\\*\\*Current:\\*\\*.*/**Current:** **$ver** (build **$build**) — (release prep)  /" \
      "$ROOT/Forth/Resources/Docs/STATUS.md" || true
  fi
  if [[ -f "$ROOT/README.md" ]]; then
    perl -i -pe "s/\\*\\*Version:\\*\\* \\*\\*[0-9.]+\\*\\* \\(build \\*\\*[0-9]+\\*\\*\\)/**Version:** **$ver** (build **$build**)/" \
      "$ROOT/README.md" || true
  fi
  if [[ -f "$ROOT/DESIGN.md" ]]; then
    perl -i -pe "s/Marketing \\*\\*[0-9.]+\\*\\* \\/ build \\*\\*[0-9]+\\*\\*/Marketing **$ver** \\/ build **$build**/" \
      "$ROOT/DESIGN.md" || true
  fi
  if [[ -f "$ROOT/Forth/Resources/Docs/Agent-channel.md" ]]; then
    # e.g. current **2.0.2**, build **3**, banner `…`
    perl -i -pe "s/current \\*\\*[0-9.]+\\*\\*, build \\*\\*[0-9]+\\*\\*, banner \`[^\`]*\`/current **$ver**, build **$build**, banner \`$stamp\`/" \
      "$ROOT/Forth/Resources/Docs/Agent-channel.md" || true
  fi

  ok "bumped to $ver / $build"
  note "Touched: pbxproj, Forth/Info.plist, banners, STATUS/README/DESIGN/Agent-channel (best-effort)"
  note "Review STATUS section text before shipping."
}

# --- archive --------------------------------------------------------------

copy_app_from_archive() {
  local archive="$1" name="$2" dest_dir="$3"
  local src="$archive/Products/Applications/$name"
  [[ -d "$src" ]] || return 1
  rm -rf "$dest_dir/$name"
  ditto --norsrc "$src" "$dest_dir/$name"
  ok "staged $name from $(basename "$archive")"
  return 0
}

cmd_archive() {
  require_cmd xcodebuild
  mkdir -p "$BUILD_ROOT" "$STAGE_APPS"
  rm -rf "$ARCHIVE_PATH" "$ARCHIVE_64" "$STAGE_APPS"
  mkdir -p "$STAGE_APPS"

  note "=== Archive EditForth ==="
  xcodebuild \
    -project "$ROOT/EditForth.xcodeproj" \
    -scheme EditForth \
    -configuration Release \
    -destination 'platform=macOS,arch=arm64' \
    -archivePath "$ARCHIVE_PATH" \
    ENABLE_HARDENED_RUNTIME=YES \
    archive \
    | tee "$LOG_DIR/archive-editforth.txt" \
    | tail -20

  local export_dir="$BUILD_ROOT/export"
  local export_plist="$SCRIPT_DIR/developer-id-export.plist"
  [[ -f "$export_plist" ]] || die "missing $export_plist"
  rm -rf "$export_dir"
  note "=== Export Developer ID ==="
  xcodebuild \
    -exportArchive \
    -archivePath "$ARCHIVE_PATH" \
    -exportPath "$export_dir" \
    -exportOptionsPlist "$export_plist" \
    -allowProvisioningUpdates \
    | tee "$LOG_DIR/export-editforth.txt" \
    | tail -20

  [[ -d "$export_dir/EditForth.app" ]] \
    || die "Developer ID export missing EditForth.app"
  rm -rf "$STAGE_APPS/EditForth.app"
  ditto --norsrc "$export_dir/EditForth.app" "$STAGE_APPS/EditForth.app"

  # A nested Mach-O can be Developer ID with no hardened runtime. Notarization
  # rejects that. Re-sign those binaries, then the app, and keep the entitlements.
  local ident="Developer ID Application: Thomas Zimmer (X5YCJL3LJ8)"
  local ents nested
  ents=$(mktemp)
  codesign -d --entitlements :- "$STAGE_APPS/EditForth.app" >"$ents" 2>/dev/null
  while IFS= read -r nested; do
    [[ -n "$nested" ]] || continue
    [[ "$nested" == "$STAGE_APPS/EditForth.app/Contents/MacOS/EditForth" ]] && continue
    codesign --force --sign "$ident" --options runtime --timestamp "$nested"
  done < <(find "$STAGE_APPS/EditForth.app" -type f -exec file {} + | awk -F: '/Mach-O/ {print $1}')
  codesign --force --sign "$ident" --options runtime --timestamp \
    --entitlements "$ents" "$STAGE_APPS/EditForth.app"
  rm -f "$ents"
  codesign --verify --deep --strict "$STAGE_APPS/EditForth.app"
  # grep -q can SIGPIPE codesign, and pipefail then looks like a failed check.
  local sign_info
  sign_info=$(codesign -dv --verbose=4 "$STAGE_APPS/EditForth.app" 2>&1 || true)
  case "$sign_info" in
    *"Developer ID Application"*) ;;
    *) die "staged app is not signed with Developer ID Application" ;;
  esac

  # Drop archives after the export (app kept in STAGE_APPS).
  # 2.5.0+ ships one app. The 64Forth scheme is not part of this archive.
  rm -rf "$ARCHIVE_PATH" "$ARCHIVE_64" "$export_dir"
  ok "archive → $STAGE_APPS"
}

# --- dmg ------------------------------------------------------------------

cmd_dmg() {
  local force=0 out=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --force) force=1; shift ;;
      --out) out="${2:-}"; shift 2 ;;
      *) die "dmg: unknown arg $1" ;;
    esac
  done
  local ver
  ver=$(read_marketing_version)
  local dest
  if [[ -n "$out" ]]; then
    dest="$out"
  else
    dest="$RELEASES/$(dmg_name_for_version "$ver")"
  fi
  if [[ -f "$dest" && "$force" -ne 1 ]]; then
    die "DMG exists: $dest (pass --force to replace this version only)"
  fi
  [[ -d "$STAGE_APPS/EditForth.app" ]] \
    || die "missing staged EditForth.app — run archive first ($STAGE_APPS)"

  rm -rf "$STAGE_DMG"
  mkdir -p "$STAGE_DMG"
  ditto --norsrc "$STAGE_APPS/EditForth.app" "$STAGE_DMG/EditForth.app"
  # Absolute link. Finder shows it as Applications. The updater lists
  # only .app items, so this name is not a second EditForth.app.
  ln -s /Applications "$STAGE_DMG/Applications"
  [[ -L "$STAGE_DMG/Applications" ]] || die "Applications link was not created"
  cat >"$STAGE_DMG/README.txt" <<EOF
EditForth $ver
================

1. Open this disk image.
2. Drag EditForth.app onto the Applications link in this window.
3. The first time you open EditForth, macOS asks you to confirm that
   you downloaded it from the internet. Click Open.

Approval
--------
This copy is signed with a Developer ID and notarized by Apple.
It does not stop running after a week.

A Mac set to allow apps from the App Store only will still refuse it.

Apple Silicon. macOS 26 or later.
EOF

  create_dmg_from_folder "$STAGE_DMG" "$dest" "EditForth $ver"
  rm -rf "$STAGE_DMG"

  note "=== Sign disk image ==="
  codesign --sign "Developer ID Application: Thomas Zimmer (X5YCJL3LJ8)" \
    --timestamp "$dest"
  note "=== Notarize ==="
  xcrun notarytool submit "$dest" \
    --keychain-profile "Win32Forth-notary" \
    --wait | tee "$LOG_DIR/notary.txt"
  grep -q "status: Accepted" "$LOG_DIR/notary.txt" \
    || die "notarization was not Accepted (see $LOG_DIR/notary.txt)"
  xcrun stapler staple "$dest"
  xcrun stapler validate "$dest"
  ok "notarized $dest"
  print_handoff "$dest"
}

# --- prep -----------------------------------------------------------------

cmd_prep() {
  local ver="${1:-}" build="${2:-}"
  shift 2 || true
  local stamp="" force=0 skip_validate=0 skip_emit=0
  local bump_args=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --stamp) stamp="${2:-}"; bump_args+=(--stamp "$stamp"); shift 2 ;;
      --force) force=1; shift ;;
      --skip-validate) skip_validate=1; shift ;;
      --skip-emit) skip_emit=1; shift ;;
      *) die "prep: unknown arg $1" ;;
    esac
  done
  [[ -n "$ver" && -n "$build" ]] || die "usage: prep <marketing> <build> [options]"

  cmd_bump "$ver" "$build" "${bump_args[@]+"${bump_args[@]}"}"
  cmd_archive
  if [[ "$skip_validate" -eq 0 ]]; then
    cmd_validate
  else
    note "skipping validate"
  fi
  if [[ "$skip_emit" -eq 0 ]]; then
    cmd_emit_smoke
  else
    note "skipping emit-smoke"
  fi
  if [[ "$force" -eq 1 ]]; then
    cmd_dmg --force
  else
    cmd_dmg
  fi
}

# --- main -----------------------------------------------------------------

main() {
  local cmd="${1:-}"
  shift || true
  case "$cmd" in
    validate) cmd_validate "$@" ;;
    emit-smoke) cmd_emit_smoke "$@" ;;
    bump) cmd_bump "$@" ;;
    archive) cmd_archive "$@" ;;
    dmg) cmd_dmg "$@" ;;
    prep) cmd_prep "$@" ;;
    -h|--help|help|"") usage ;;
    *) die "unknown command: $cmd (try --help)" ;;
  esac
}

main "$@"
