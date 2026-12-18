# Olympus core patch (v1.1.0)

Stock Hermes skin YAML supports colours, spinner, text branding, tool
emojis/prefix, `customCSS`, and ASCII banner text only. Olympus images and
sounds need small hooks in the Hermes source. This patch (23 files, Olympus
hunks only) adds:

| Area | Files |
|---|---|
| Sound pack playback | `hermes_cli/skin_sounds.py` (new): non-blocking, thread-safe player (`pw-play` → `paplay` → `mpv` → `ffplay` → `aplay` → macOS `afplay` → Windows `winsound`), per-event cooldowns, looping `purr` tracked and stopped on turn end / Ctrl+C / exit, `HERMES_SKIN_SOUNDS=0` mute |
| Skin fields | `hermes_cli/skin_engine.py`: `banner_logo_image`, `banner_hero_image`, `banner_goodbye_image`, `splash_image`/`splash_seconds`, `sounds` dict |
| Banner/goodbye art | `hermes_cli/banner.py` + `hermes_cli/cli_render.py` (`ChatConsole` `raw=` support for `/clear`), `cli_session_mixin.py` + `cli_tui_runtime_mixin.py` (sleeping-cat goodbye) |
| Sound hooks | `cli.py`, `cli_commands_mixin.py`, `cli_loops_mixin.py`, `cli_chat_turn_mixin.py` (done/error/purr), `cli_modal_mixin.py` (approve/deny), `cli_model_switch_mixin.py`, `cli_tui_mixin.py`, `cli_tui_runtime_mixin.py` |
| TUI, Desktop & gateway contracts | `gateway/session_skin.py`, `tui_gateway/change_watcher.py`, `tui_gateway/contracts/events.py`, `apps/shared/src/skin.ts`, `apps/shared/src/gateway-contract.generated.ts`, `apps/shared/src/gateway-contract.openrpc.json`, `ui-tui/src/theme.ts`, `ui-tui/src/components/branding.tsx`, `ui-tui/src/app/createGatewayEventHandler.ts`, `ui-tui/src/lib/bannerImage.ts` (new) |

Snapshot base: hermes-agent `v1.0.6` (`bfc3c81caa2837c53baa6930c3c9a458b1c0acc0`).

`install.sh` / `install.ps1` apply it automatically when `~/.hermes/hermes-agent`
(or `$HERMES_AGENT_DIR`) is a git checkout:
1. Skips cleanly if already applied (`git apply -R --check`).
2. Applies cleanly if on the base commit (`git apply --check`).
3. On other commits, splits the patch per-file and applies each file
   independently with `--3way`, rolling back only any individual file that
   conflicts (and regenerating gateway contracts if needed) so your checkout
   is never left broken with conflict markers.
4. Automatically rebuilds `ui-tui/dist/entry.js` when `node` + `esbuild` are present.

After a future `hermes update`, re-run `install.sh` / `install.ps1` to re-apply
core hooks and rebuild `ui-tui`. Reverse anytime with
`bash olympus/uninstall.sh --revert-core` or `pwsh olympus/uninstall.ps1 -RevertCore`.
