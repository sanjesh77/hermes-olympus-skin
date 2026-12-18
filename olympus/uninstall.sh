#!/usr/bin/env bash
# Remove the Hermes Olympus skin, art/sounds and Kitty palette (v1.1.0).
# Backups (*.bak-install-*) and other skins' assets are preserved.
# Pass --revert-core to also reverse olympus-core.patch from a Hermes checkout.
set -euo pipefail

REVERT_CORE=0
for a in "$@"; do
  case "$a" in
    --revert-core) REVERT_CORE=1 ;;
    -h|--help)
      cat <<'EOF'
Usage: bash olympus/uninstall.sh [--revert-core] [-h|--help]

Removes the Hermes Olympus skin YAML, PNG/WAV assets, and Kitty palette.
Backups (*.bak-install-*) and unrelated skin assets are preserved.

Options:
  --revert-core   also reverse olympus-core.patch from ~/.hermes/hermes-agent (or $HERMES_AGENT_DIR)
  -h, --help      show this help message
EOF
      exit 0
      ;;
    *) echo "unknown option: $a" >&2; exit 2 ;;
  esac
done

H="${HERMES_HOME:-${HOME:-}/.hermes}"
H="${H%/}"
S="$H/skins"
K="${XDG_CONFIG_HOME:-${HOME:-}/.config}/kitty"

PATCH_COPY=""
self="${BASH_SOURCE[0]:-}"
if [ -n "$self" ] && [ -f "$self" ]; then
  SCRIPT_DIR="$(cd "$(dirname "$self")" && pwd)"
  [ -f "$SCRIPT_DIR/core/patches/olympus-core.patch" ] && PATCH_COPY="$SCRIPT_DIR/core/patches/olympus-core.patch"
fi
if [ -z "$PATCH_COPY" ] && [ -f "$S/.olympus-core.patch" ]; then
  PATCH_COPY="$S/.olympus-core.patch"
fi

rm -f "$S/hermes-olympus.yaml" "$S/.olympus-core.patch"
rm -f "$S/assets/hermes-olympus-cat.png" \
      "$S/assets/hermes-olympus-logo.png" \
      "$S/assets/hermes-olympus-sleeping-cat.png"
rm -f "$S/assets/sounds/olympus-"*.wav \
      "$S/assets/sounds/SOURCES-purr.txt"
rmdir "$S/assets/sounds" "$S/assets" 2>/dev/null || true
rm -f "$K/hermes-olympus.conf"

if [ "$REVERT_CORE" = 1 ]; then
  AGENT="${HERMES_AGENT_DIR:-$H/hermes-agent}"
  REVERTED=0
  TUI_REVERTED=0
  if [ -n "$PATCH_COPY" ] && [ -f "$PATCH_COPY" ] && command -v git >/dev/null 2>&1 && git -C "$AGENT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    if git -C "$AGENT" apply -R --check "$PATCH_COPY" 2>/dev/null; then
      git -C "$AGENT" apply -R "$PATCH_COPY"
      REVERTED=1
      TUI_REVERTED=1
      echo "OK core patch reversed from $AGENT"
    else
      # Per-file reverse fallback (handles --3way installs on drifted upstream versions)
      TMPWORK="$(mktemp -d)"
      trap 'rm -rf "$TMPWORK"' EXIT
      awk -v dir="$TMPWORK" '
        /^diff --git / { n++; fname = sprintf("%s/%03d.patch", dir, n); if (out) close(out); out = fname }
        out { print > out }
        END { if (out) close(out) }
      ' "$PATCH_COPY"
      for part in "$TMPWORK"/*.patch; do
        [ -f "$part" ] || continue
        target="$(awk '/^diff --git / { sub(/^b\//, "", $4); print $4; exit }' "$part")"
        [ -n "$target" ] || continue
        # Skip files that are already clean (e.g. skipped during install)
        if [ -z "$(git -C "$AGENT" status --porcelain -- "$target" 2>/dev/null || true)" ]; then
          continue
        fi
        if git -C "$AGENT" apply -R --check "$part" 2>/dev/null && git -C "$AGENT" apply -R "$part" 2>/dev/null; then
          REVERTED=$((REVERTED + 1))
          case "$target" in ui-tui/*|apps/shared/*) TUI_REVERTED=1 ;; esac
        else
          # Save pre-reverse copy so failed --3way never leaves conflict markers
          cp "$AGENT/$target" "$TMPWORK/orig.bak" 2>/dev/null || true
          if git -C "$AGENT" apply -R --3way "$part" 2>/dev/null; then
            git -C "$AGENT" reset -q -- "$target" 2>/dev/null || true
            REVERTED=$((REVERTED + 1))
            case "$target" in ui-tui/*|apps/shared/*) TUI_REVERTED=1 ;; esac
          else
            git -C "$AGENT" reset -q -- "$target" 2>/dev/null || true
            [ -f "$TMPWORK/orig.bak" ] && mv -f "$TMPWORK/orig.bak" "$AGENT/$target"
          fi
          rm -f "$TMPWORK/orig.bak"
        fi
      done
      rm -f "$AGENT/hermes_cli/skin_sounds.py" "$AGENT/ui-tui/src/lib/bannerImage.ts"
      [ "$REVERTED" -gt 0 ] && echo "OK core patch reversed from $AGENT ($REVERTED files)" || echo "NOTE: core patch not applied at $AGENT."
    fi
    if [ "$TUI_REVERTED" = 1 ] && [ -d "$AGENT/ui-tui/dist" ] && [ -f "$AGENT/scripts/build/tui.mjs" ]; then
      NODE_BIN=""
      for cand in "$H"/tools/node-*/bin/node; do
        [ -x "$cand" ] && { NODE_BIN="$cand"; break; }
      done
      [ -z "$NODE_BIN" ] && NODE_BIN="$(command -v node 2>/dev/null || true)"
      if [ -n "$NODE_BIN" ] && [ -e "$AGENT/ui-tui/node_modules/esbuild" ]; then
        (cd "$AGENT/ui-tui" && "$NODE_BIN" ../scripts/build/tui.mjs >/dev/null) && echo "OK ui-tui rebuilt" || true
      fi
    fi
  else
    echo "NOTE: could not find Hermes git checkout at $AGENT or patch file; skipping --revert-core."
  fi
fi

# Reset display.skin to default if it still points to hermes-olympus
if [ -f "$H/config.yaml" ] && grep -Eq "^[[:space:]]*skin:[[:space:]]*['\"]?hermes-olympus['\"]?[[:space:]]*$" "$H/config.yaml"; then
  HERMES_BIN="$(command -v hermes 2>/dev/null || true)"
  if [ -z "$HERMES_BIN" ] && [ -x "${HOME:-}/.local/bin/hermes" ]; then
    HERMES_BIN="${HOME:-}/.local/bin/hermes"
  fi
  if [ -n "$HERMES_BIN" ] && "$HERMES_BIN" config set display.skin default >/dev/null 2>&1; then
    echo "OK display.skin reset to default"
  else
    echo "NOTE: display.skin in $H/config.yaml still points to hermes-olympus — run: hermes config set display.skin default"
  fi
fi

echo "Olympus skin removed."
echo "If you added 'include $K/hermes-olympus.conf' to kitty.conf, remove that line as well."
