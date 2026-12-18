#!/usr/bin/env bash
# Hermes Olympus skin — resilient installer (v1.1.0).
set -euo pipefail

REPO_URL="${OLYMPUS_REPO_URL:-https://github.com/sanjesh77/hermes-olympus-skin.git}"
HERMES_HOME="${HERMES_HOME:-${HOME:-}/.hermes}"
HERMES_HOME="${HERMES_HOME%/}"
SKINS_DIR="$HERMES_HOME/skins"
KITTY_DIR="${XDG_CONFIG_HOME:-${HOME:-}/.config}/kitty"
SKIN="hermes-olympus"
CORE=1
KITTY=1
DRY=0
PATCH_BASE="bfc3c81caa2837c53baa6930c3c9a458b1c0acc0"

usage() {
  cat <<'EOF'
Hermes Olympus skin — one-command installer (v1.1.0).

Usage:
  curl -fsSL https://raw.githubusercontent.com/sanjesh77/hermes-olympus-skin/main/olympus/install.sh | bash
  bash olympus/install.sh [--core] [--no-core] [--no-kitty] [--dry-run] [-h|--help]

Options:
  --core       apply Hermes source patch when a checkout is found (default)
  --no-core    skip Hermes source patch (colours/branding only)
  --no-kitty   skip Kitty palette copy
  --dry-run    print actions without modifying files
  -h, --help   show this help message
EOF
}

for a in "$@"; do
  case "$a" in
    --core) CORE=1 ;;
    --no-core) CORE=0 ;;
    --no-kitty) KITTY=0 ;;
    --dry-run) DRY=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $a" >&2; exit 2 ;;
  esac
done

run() {
  if [ "$DRY" = 1 ]; then
    echo "  [dry-run] $*"
  else
    echo "  $*"
    "$@"
  fi
}

say() { printf '%s\n' "$*"; }

# --- locate sources (local clone, or temporary clone when piped via curl) ---
SRC=""
TMPWORK=""
cleanup() {
  if [ -n "$TMPWORK" ] && [ -d "$TMPWORK" ]; then
    rm -rf "$TMPWORK"
  fi
}
trap cleanup EXIT

TMPWORK="$(mktemp -d)"

self="${BASH_SOURCE[0]:-}"
if [ -n "$self" ] && [ -f "$self" ] && [ -d "$(dirname "$self")/skins" ]; then
  SRC="$(cd "$(dirname "$self")" && pwd)"
fi

if [ -z "$SRC" ]; then
  case "$REPO_URL" in
    *sanjesh77*)
      echo "Error: replace sanjesh77 with the GitHub repository owner before remote install (or set OLYMPUS_REPO_URL)." >&2
      exit 2
      ;;
  esac
  if ! command -v git >/dev/null 2>&1; then
    echo "Error: git is required for remote installation." >&2
    exit 1
  fi
  say "Cloning $REPO_URL ..."
  git clone --depth 1 -q "$REPO_URL" "$TMPWORK/repo"
  SRC="$TMPWORK/repo/olympus"
fi

say "Source: $SRC"
say "Hermes home: $HERMES_HOME  •  skin to activate: $SKIN"

# --- helper: render a config file with rewritten asset prefix if HERMES_HOME is custom ---
render_with_prefix() {
  local src_file="$1"
  local out_file="$2"
  local target_assets="$SKINS_DIR/assets/"
  if [ -n "${HOME:-}" ] && [ "$HERMES_HOME" = "${HOME%/}/.hermes" ]; then
    cp "$src_file" "$out_file"
    return 0
  fi
  awk -v old="~/.hermes/skins/assets/" -v rep="$target_assets" '{
    while ((idx = index($0, old)) > 0) {
      $0 = substr($0, 1, idx - 1) rep substr($0, idx + length(old))
    }
    print
  }' "$src_file" > "$out_file"
}

install_config_file() {
  local src_file="$1"
  local dst_file="$2"
  local label="$3"
  local rendered="$TMPWORK/rendered.$(basename "$dst_file")"
  render_with_prefix "$src_file" "$rendered"
  if [ -e "$dst_file" ]; then
    if cmp -s "$rendered" "$dst_file"; then
      say "  $label (up to date)"
      return 0
    fi
    run cp "$dst_file" "$dst_file.bak-install-$STAMP"
  fi
  if [ "$DRY" = 1 ]; then
    echo "  [dry-run] install $src_file -> $dst_file"
  else
    echo "  cp $src_file $dst_file"
    cp "$rendered" "$dst_file"
  fi
}

split_patch() {
  local patch_file="$1"
  local out_dir="$2"
  mkdir -p "$out_dir"
  awk -v dir="$out_dir" '
    /^diff --git / {
      n++
      fname = sprintf("%s/%03d.patch", dir, n)
      if (out) close(out)
      out = fname
    }
    out { print > out }
    END { if (out) close(out) }
  ' "$patch_file"
}

find_hermes_node() {
  local cand
  for cand in "$HERMES_HOME"/tools/node-*/bin/node; do
    [ -x "$cand" ] && { printf '%s\n' "$cand"; return 0; }
  done
  command -v node 2>/dev/null || true
}

rebuild_tui_if_needed() {
  local agent="$1"
  local node_bin
  node_bin="$(find_hermes_node)"
  if [ -d "$agent/ui-tui/dist" ] && [ -f "$agent/scripts/build/tui.mjs" ]; then
    if [ -n "$node_bin" ] && [ -e "$agent/ui-tui/node_modules/esbuild" ]; then
      say "Rebuilding ui-tui bundle..."
      if (cd "$agent/ui-tui" && "$node_bin" ../scripts/build/tui.mjs >/dev/null); then
        say "OK ui-tui rebuilt ($agent/ui-tui/dist/entry.js)"
      else
        say "WARN: ui-tui rebuild failed — run manually: pnpm --dir $agent/ui-tui run build"
      fi
    else
      say "NOTE: pre-built ui-tui/dist detected — rebuild ui-tui if you use the Ink TUI bundle."
    fi
  fi
}

# --- skins + assets + sounds (idempotent, backs up existing modified YAML) ---
run mkdir -p "$SKINS_DIR"
STAMP="$(date +%Y%m%d-%H%M%S)"

install_config_file "$SRC/skins/hermes-olympus.yaml" "$SKINS_DIR/hermes-olympus.yaml" "hermes-olympus.yaml"
run mkdir -p "$SKINS_DIR/assets"
if [ "$DRY" = 1 ]; then
  echo "  [dry-run] cp -R $SRC/skins/assets/. $SKINS_DIR/assets/"
else
  cp -R "$SRC/skins/assets/." "$SKINS_DIR/assets/"
fi

if [ "$DRY" = 1 ]; then
  say "  [dry-run] skins + assets would be installed into $SKINS_DIR"
else
  say "OK skins installed: $(find "$SKINS_DIR/assets" -name '*.wav' 2>/dev/null | wc -l | tr -d ' ') wavs"
fi

# --- Kitty palette (idempotent, backs up existing modified palette) ---
if [ "$KITTY" = 1 ]; then
  if [ -d "$KITTY_DIR" ]; then
    install_config_file "$SRC/kitty/$SKIN.conf" "$KITTY_DIR/$SKIN.conf" "$SKIN.conf"
    if [ -f "$KITTY_DIR/kitty.conf" ] && grep -Eq "^[[:space:]]*include[[:space:]].*${SKIN}\.conf" "$KITTY_DIR/kitty.conf"; then
      say "OK Kitty palette ready (already included in $KITTY_DIR/kitty.conf)"
    else
      say "Kitty palette (manual, once): add to $KITTY_DIR/kitty.conf ->  include $KITTY_DIR/$SKIN.conf"
    fi
  else
    say "NOTE: Kitty config dir $KITTY_DIR not found — skipping palette copy."
  fi
fi

# --- optional: core hooks for a Hermes source checkout ---
AGENT="${HERMES_AGENT_DIR:-}"
if [ -z "$AGENT" ]; then
  if [ -d "$HERMES_HOME/hermes-agent" ]; then
    AGENT="$HERMES_HOME/hermes-agent"
  elif [ -n "${HOME:-}" ] && [ -d "${HOME%/}/hermes-agent" ]; then
    AGENT="${HOME%/}/hermes-agent"
  else
    AGENT="$HERMES_HOME/hermes-agent"
  fi
fi

PATCH_APPLIED=0
TUI_CHANGED=0
if [ "$CORE" = 1 ]; then
  PATCH_FILE="$SRC/core/patches/olympus-core.patch"
  if command -v git >/dev/null 2>&1 && git -C "$AGENT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    say "Core: patching Hermes checkout at $AGENT"
    HEADNOW="$(git -C "$AGENT" rev-parse HEAD 2>/dev/null || echo unknown)"
    if [ "$HEADNOW" != "$PATCH_BASE" ]; then
      say "NOTE: checkout HEAD $HEADNOW != patch base $PATCH_BASE — using --3way / per-file fallback if needed."
    fi
    if [ "$DRY" = 1 ]; then
      echo "  [dry-run] git -C $AGENT apply $PATCH_FILE"
    elif git -C "$AGENT" apply -R --check "$PATCH_FILE" 2>/dev/null; then
      say "OK core patch already applied"
      PATCH_APPLIED=1
      TUI_CHANGED=1
    elif git -C "$AGENT" apply --check "$PATCH_FILE" 2>/dev/null; then
      git -C "$AGENT" apply "$PATCH_FILE" && say "OK core patch applied" && PATCH_APPLIED=1 && TUI_CHANGED=1
    else
      # Per-file resilient fallback: a drift in 1 upstream file never breaks the other 22 files.
      split_patch "$PATCH_FILE" "$TMPWORK/parts"
      APPLIED=0
      ALREADY=0
      SKIPPED=0
      EVENTS_APPLIED=0
      CONTRACTS_NEED_GEN=0
      FAILED_LIST=""
      for part in "$TMPWORK/parts"/*.patch; do
        [ -f "$part" ] || continue
        target="$(awk '/^diff --git / { sub(/^b\//, "", $4); print $4; exit }' "$part")"
        [ -n "$target" ] || continue
        is_new=0
        grep -q "^new file mode " "$part" && is_new=1
        is_gen=0
        case "$target" in
          apps/shared/src/gateway-contract.*) is_gen=1 ;;
        esac

        if git -C "$AGENT" apply -R --check "$part" 2>/dev/null; then
          ALREADY=$((ALREADY + 1))
          continue
        fi

        if [ "$is_new" = 1 ] && [ -e "$AGENT/$target" ]; then
          if git -C "$AGENT" ls-files --error-unmatch "$target" >/dev/null 2>&1; then
            SKIPPED=$((SKIPPED + 1))
            FAILED_LIST="$FAILED_LIST $target(tracked)"
            continue
          fi
          # Untracked file left behind by `hermes update` stash: refresh cleanly from patch
          cp "$AGENT/$target" "$TMPWORK/untracked.bak"
          rm -f "$AGENT/$target"
          if git -C "$AGENT" apply "$part" 2>/dev/null; then
            if cmp -s "$TMPWORK/untracked.bak" "$AGENT/$target"; then
              ALREADY=$((ALREADY + 1))
            else
              APPLIED=$((APPLIED + 1))
              case "$target" in ui-tui/*|apps/shared/*) TUI_CHANGED=1 ;; esac
            fi
          else
            mv -f "$TMPWORK/untracked.bak" "$AGENT/$target"
            SKIPPED=$((SKIPPED + 1))
            FAILED_LIST="$FAILED_LIST $target"
          fi
          rm -f "$TMPWORK/untracked.bak"
          continue
        fi

        if [ "$is_new" = 0 ] && [ -n "$(git -C "$AGENT" status --porcelain -- "$target" 2>/dev/null || true)" ]; then
          SKIPPED=$((SKIPPED + 1))
          FAILED_LIST="$FAILED_LIST $target(dirty)"
          continue
        fi

        if git -C "$AGENT" apply --check "$part" 2>/dev/null && git -C "$AGENT" apply "$part" 2>/dev/null; then
          APPLIED=$((APPLIED + 1))
          [ "$target" = "tui_gateway/contracts/events.py" ] && EVENTS_APPLIED=1
          case "$target" in ui-tui/*|apps/shared/*) TUI_CHANGED=1 ;; esac
        elif git -C "$AGENT" apply --3way "$part" 2>/dev/null; then
          # Unstage any index entry left by --3way so working tree stays clean for `hermes update`
          git -C "$AGENT" reset -q -- "$target" 2>/dev/null || true
          APPLIED=$((APPLIED + 1))
          [ "$target" = "tui_gateway/contracts/events.py" ] && EVENTS_APPLIED=1
          case "$target" in ui-tui/*|apps/shared/*) TUI_CHANGED=1 ;; esac
        else
          # Clean rollback of ONLY this single file
          if [ "$is_new" = 1 ]; then
            git -C "$AGENT" reset -q -- "$target" 2>/dev/null || true
            rm -f "$AGENT/$target"
          else
            git -C "$AGENT" reset -q -- "$target" 2>/dev/null || true
            git -C "$AGENT" checkout -q -- "$target" 2>/dev/null || true
          fi
          if [ "$is_gen" = 1 ]; then
            CONTRACTS_NEED_GEN=1
          else
            SKIPPED=$((SKIPPED + 1))
            FAILED_LIST="$FAILED_LIST $target"
          fi
        fi
      done

      # Regenerate gateway contracts cleanly if events.py applied and contract files drifted
      if [ "$CONTRACTS_NEED_GEN" = 1 ] && [ "$EVENTS_APPLIED" = 1 ] && [ -x "$AGENT/scripts/gen_gateway_contracts.py" ]; then
        if "$AGENT/scripts/gen_gateway_contracts.py" >/dev/null 2>&1; then
          APPLIED=$((APPLIED + 1))
          TUI_CHANGED=1
          CONTRACTS_NEED_GEN=0
        fi
      fi

      if [ "$APPLIED" -gt 0 ] || [ "$ALREADY" -gt 0 ]; then
        PATCH_APPLIED=1
        say "OK core patch (applied: $APPLIED, already: $ALREADY, skipped: $SKIPPED)"
        if [ -n "$FAILED_LIST" ]; then
          say "NOTE: skipped files (upstream drifted or locally modified):$FAILED_LIST"
        fi
      else
        say "WARN: core patch could not apply cleanly; checkout left untouched (colours/branding tier active)."
      fi
    fi

    if [ "$DRY" = 0 ] && [ "$PATCH_APPLIED" = 1 ]; then
      cp "$PATCH_FILE" "$SKINS_DIR/.olympus-core.patch" 2>/dev/null || true
      rebuild_tui_if_needed "$AGENT"
    fi
  else
    say "WARN: no Hermes git checkout at $AGENT — skins installed anyway (colours/branding only)."
  fi
fi

# --- activate ---
HERMES_BIN=""
if command -v hermes >/dev/null 2>&1; then
  HERMES_BIN="$(command -v hermes)"
else
  for cand in "${HOME:-}/.local/bin/hermes" "$HERMES_HOME/.venv/bin/hermes" "$AGENT/.venv/bin/hermes"; do
    if [ -x "$cand" ]; then
      HERMES_BIN="$cand"
      break
    fi
  done
fi

if [ "$DRY" = 1 ]; then
  echo "  [dry-run] ${HERMES_BIN:-hermes} config set display.skin $SKIN"
elif [ -n "$HERMES_BIN" ]; then
  if "$HERMES_BIN" config set display.skin "$SKIN"; then
    say "OK active skin: $SKIN"
  else
    say "WARN: '$HERMES_BIN config set display.skin $SKIN' failed — set display.skin: $SKIN in $HERMES_HOME/config.yaml."
  fi
else
  say "NOTE: 'hermes' not found on PATH — activate manually via:"
  say "      hermes config set display.skin $SKIN"
  say "      (or add 'display: { skin: $SKIN }' to $HERMES_HOME/config.yaml)"
fi

say ""
if [ "$DRY" = 1 ]; then
  say "Dry-run complete (=^･ω･^=)  No files were modified."
else
  say "Done (=^･ω･^=)  Start a NEW hermes session to see Olympus."
  say "Note: after a future 'hermes update', re-run install.sh to re-apply core hooks + rebuild TUI."
  say "Switch anytime in Hermes:  /skin $SKIN   •   Undo: bash olympus/uninstall.sh --revert-core"
fi
