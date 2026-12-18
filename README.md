<div align="center">

<img src="docs/assets/hermes-olympus-cat.png" alt="Olympus winged cat hero" width="220">

# Hermes Olympus — skin pack

**A golden winged-cat skin for [Hermes Agent](https://github.com/NousResearch/hermes-agent):**
warm TrueColor chrome, laurel branding, a 16-sound feline pack, sleeping-cat goodbye art — silent-safe on any terminal or desktop client.

![license](https://img.shields.io/badge/license-MIT-gold) ![version](https://img.shields.io/badge/version-1.1.0-D4A442) ![skin-1](https://img.shields.io/badge/skin-1-FFD76A) ![sounds-16](https://img.shields.io/badge/sounds-16-FF9EBB) ![terminal-kitty](https://img.shields.io/badge/terminal-kitty%20(optional)-5EEAD4)

</div>

## Install — one command

Linux / macOS / WSL / Git Bash:

```bash
curl -fsSL https://raw.githubusercontent.com/sanjesh77/hermes-olympus-skin/main/olympus/install.sh | bash
```

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/sanjesh77/hermes-olympus-skin/main/olympus/install.ps1 | iex
```

Art + sounds land in `~/.hermes/skins/`, the matching Kitty palette is
copied (when Kitty is installed), a Hermes source checkout is patched for
full effects (safely rolled back on version-drift conflicts), and any
existing modified skin YAML / Kitty palette files are backed up as
`*.bak-install-<timestamp>` first.

Options (from a clone):

```bash
git clone https://github.com/sanjesh77/hermes-olympus-skin.git && cd hermes-olympus-skin
bash olympus/install.sh                  # full install + activate
bash olympus/install.sh --no-core        # colours/branding only, no source patch
bash olympus/install.sh --no-kitty       # skip Kitty palette copy
bash olympus/install.sh --dry-run        # print actions, change nothing
bash olympus/uninstall.sh                # remove Olympus skin/assets/Kitty conf
bash olympus/uninstall.sh --revert-core  # also reverse the Hermes core patch
```

Then start a **new** Hermes session. Switch in-session anytime with `/skin hermes-olympus`.

## The skin

- **Palette:** warm gold chrome on `#17110C`, with distinct tool/thinking/
  diff/syntax tints, a full light-mode set (`#FFF6E8`), and Desktop `customCSS`
- **Hero art:** cat (`805×900`, 36 cols) + laurel logo (`1200×648`, 36 cols) + sleeping-cat goodbye (`779×521`, 45 cols)
- **Sounds:** 16 WAVs, 15 on (`purr` off by default)

<img src="olympus/skins/assets/hermes-olympus-logo.png" alt="Golden laurel logo" width="420">

## Sound pack — 16 WAVs, 44.1 kHz mono

`welcome · send · done · error · help · tab · switch · session · approve ·
deny · clear · empty · paste · interrupt · sleep · purr (looping, 7.20 s)`

Playback is non-blocking (never stalls typing): `pw-play` → `paplay` → `mpv`
→ `ffplay` → `aplay` → macOS `afplay` → Windows `winsound`. When enabled,
`purr` loops while Hermes is thinking and stops cleanly on finish / Ctrl+C /
exit. No player or audio device = silent no-op.
The purr is a trimmed seamless loop of Mysid's public-domain “Purring cat.oga”
(Wikimedia Commons) — see `olympus/skins/assets/sounds/SOURCES-purr.txt`.

## Kitty extras (optional)

- Matching palette: `olympus/kitty/hermes-olympus.conf` — add
  `include ~/.config/kitty/hermes-olympus.conf` to `kitty.conf` (also sets
  Kitty's terminal bell to `olympus-send.wav`).

## How it works: two tiers

Stock Hermes understands colours, spinner, text branding, and Desktop
`customCSS` from a skin YAML — the image fields (`banner_logo_image`,
`banner_hero_image`, `banner_goodbye_image`, `splash_image`, …) and the
`sounds` dict are Olympus additions. So:

- **Colours-only (any install):** YAML + art + sound files + Kitty palette +
  Desktop `customCSS`. Works everywhere, including pip/PyPI installs and
  Hermes Desktop.
- **Full effects (default when a source checkout is found):** the installer
  also applies `olympus/core/patches/olympus-core.patch` (snapshot base:
  hermes-agent `bfc3c81caa` / `v1.0.6`) to `~/.hermes/hermes-agent` — sound hooks and
  banner/goodbye images in CLI + TUI, and automatically rebuilds `ui-tui/dist`
  when Node is present. On newer/older commits it falls back to per-file
  `--3way` (rolling back only any individual file that conflicts, never breaking
  the checkout) — see [`olympus/core/README.md`](olympus/core/README.md).
  After a future `hermes update`, re-run `install.sh` / `install.ps1` to
  re-apply core hooks and rebuild `ui-tui`.

## Troubleshooting & tips

- **Enable the thinking purr:** uncomment the `# purr:` line in `~/.hermes/skins/hermes-olympus.yaml`.
- **Mute sounds temporarily:** run `HERMES_SKIN_SOUNDS=0 hermes` (no YAML edits needed).
- **No images showing?** PNG banner/goodbye graphics require a direct Kitty TTY (not `tmux`/`zellij` or non-Kitty terminals, which cleanly show TrueColor text art instead).
- **Using the Ink TypeScript TUI (`ui-tui/dist`)?** The installer automatically rebuilds `ui-tui/dist/entry.js` when Node + `esbuild` are present (`pnpm --dir ui-tui run build` manually if needed).
- **Custom Hermes directory?** Set `HERMES_HOME=/path/to/hermes` and/or `HERMES_AGENT_DIR=/path/to/hermes-agent` before running `install.sh` / `install.ps1` — asset paths are rewritten automatically.
- **Clean uninstall:** `bash olympus/uninstall.sh --revert-core` (or `pwsh olympus/uninstall.ps1 -RevertCore`) — automatically resets `display.skin` back to `default` and rebuilds `ui-tui`.

## Repo layout

```
olympus/                    install.sh, uninstall.sh, install.ps1, uninstall.ps1,
                            skins/ (olympus yaml + assets), kitty/, core/ (patch + player)
docs/                       project page (GitHub Pages)
README.md / LICENSE
```

PNGs are lossless RGBA with transparent backgrounds. WAVs are stored uncompressed (44.1 kHz, 16-bit mono) for instant playback.

## Credits & license

MIT (see `LICENSE`). Original fan art/sounds for Hermes Agent; an independent
community skin, not affiliated with Nous Research. Purr source noted above.

(=^･ω･^=)✦
