# Hermes Olympus — Olympus only

Just the `hermes-olympus` skin: YAML, cat/laurel art, 16-sound pack,
Kitty palette, and the Hermes core patch for full effects.

Run from this `olympus/` directory (or prefix `olympus/` from repo root):

```bash
bash install.sh                  # install Olympus, patch checkout, activate it
bash install.sh --no-core        # colours/branding only, no Hermes source patch
bash install.sh --no-kitty       # skip Kitty palette copy
bash install.sh --dry-run        # print actions without changing files
bash uninstall.sh                # remove Olympus skin/assets/Kitty conf
bash uninstall.sh --revert-core  # also reverse the core patch
```

Windows PowerShell:

```powershell
pwsh install.ps1 [-NoCore] [-NoKitty] [-DryRun]
pwsh uninstall.ps1 [-RevertCore]
```

One-command:

```bash
curl -fsSL https://raw.githubusercontent.com/sanjesh77/hermes-olympus-skin/main/olympus/install.sh | bash
```

Full details: `core/README.md` in this folder. Start a **new** Hermes
session after installing.
