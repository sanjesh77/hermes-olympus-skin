<#
.SYNOPSIS
  Hermes Olympus skin — Windows PowerShell installer (v1.1.0, PowerShell 5.1 & 7+).
.EXAMPLE
  pwsh olympus/install.ps1
  pwsh olympus/install.ps1 -NoCore
  pwsh olympus/install.ps1 -DryRun
#>
[CmdletBinding()]
param(
  [switch]$NoCore,
  [switch]$NoKitty,
  [switch]$DryRun
)

$ErrorActionPreference = "Stop"

$RepoUrl = if ($env:OLYMPUS_REPO_URL) { $env:OLYMPUS_REPO_URL } else { "https://github.com/sanjesh77/hermes-olympus-skin.git" }
$HermesHome = (if ($env:HERMES_HOME) { $env:HERMES_HOME } else { Join-Path $HOME ".hermes" }).TrimEnd("\", "/")
$SkinsDir = Join-Path $HermesHome "skins"
$KittyBase = if ($env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME } else { Join-Path $HOME ".config" }
$KittyDir = Join-Path $KittyBase "kitty"
$Skin = "hermes-olympus"
$PatchBase = "bfc3c81caa2837c53baa6930c3c9a458b1c0acc0"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Invoke-Step {
  param([string]$Label, [scriptblock]$Action)
  if ($DryRun) {
    Write-Host "  [dry-run] $Label"
  } else {
    Write-Host "  $Label"
    & $Action
  }
}

function Install-RenderedFile {
  param([string]$SrcPath, [string]$DstPath, [string]$Stamp, [string]$TargetAssetsPrefix, [bool]$ShouldRewrite)
  $Content = [System.IO.File]::ReadAllText($SrcPath, $Utf8NoBom)
  if ($ShouldRewrite) {
    $Content = $Content.Replace("~/.hermes/skins/assets/", $TargetAssetsPrefix)
  }
  if (Test-Path $DstPath) {
    $Existing = [System.IO.File]::ReadAllText($DstPath, $Utf8NoBom)
    if ($Existing -ceq $Content) {
      Write-Host "  $(Split-Path $DstPath -Leaf) (up to date)"
      return
    }
    Invoke-Step "backup existing $DstPath" { Copy-Item $DstPath "$DstPath.bak-install-$Stamp" -Force }
  }
  Invoke-Step "install $(Split-Path $DstPath -Leaf) -> $DstPath" {
    [System.IO.File]::WriteAllText($DstPath, $Content, $Utf8NoBom)
  }
}

function Split-GitPatch {
  param([string]$PatchPath, [string]$OutDir)
  New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
  $Lines = [System.IO.File]::ReadAllLines($PatchPath, $Utf8NoBom)
  $Parts = New-Object System.Collections.Generic.List[string]
  $Buf = New-Object System.Collections.Generic.List[string]
  $Idx = 0
  foreach ($line in $Lines) {
    if ($line -match '^diff --git ') {
      if ($Buf.Count -gt 0) {
        $Idx++
        $File = Join-Path $OutDir ("{0:D3}.patch" -f $Idx)
        [System.IO.File]::WriteAllText($File, (($Buf -join "`n") + "`n"), $Utf8NoBom)
        $Parts.Add($File)
        $Buf.Clear()
      }
    }
    if ($line -match '^diff --git ' -or $Buf.Count -gt 0) {
      $Buf.Add($line)
    }
  }
  if ($Buf.Count -gt 0) {
    $Idx++
    $File = Join-Path $OutDir ("{0:D3}.patch" -f $Idx)
    [System.IO.File]::WriteAllText($File, (($Buf -join "`n") + "`n"), $Utf8NoBom)
    $Parts.Add($File)
  }
  return $Parts
}

function Find-HermesNode {
  param([string]$HermesDir)
  $ToolsDir = Join-Path $HermesDir "tools"
  if (Test-Path $ToolsDir) {
    $Hit = Get-ChildItem -Path $ToolsDir -Directory -Filter "node-*" -ErrorAction SilentlyContinue |
      ForEach-Object { Join-Path $_.FullName "node.exe"; Join-Path $_.FullName "bin\node.exe"; Join-Path $_.FullName "bin\node" } |
      Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($Hit) { return $Hit }
  }
  $Cmd = Get-Command node -ErrorAction SilentlyContinue
  if ($Cmd) { return $Cmd.Source }
  return $null
}

function Rebuild-TuiIfNeeded {
  param([string]$AgentDir, [string]$HermesDir)
  $DistDir = Join-Path $AgentDir "ui-tui\dist"
  $BuildScript = Join-Path $AgentDir "scripts\build\tui.mjs"
  $EsbuildDir = Join-Path $AgentDir "ui-tui\node_modules\esbuild"
  $NodeBin = Find-HermesNode $HermesDir
  if ((Test-Path $DistDir) -and (Test-Path $BuildScript)) {
    if ($NodeBin -and (Test-Path $EsbuildDir)) {
      Write-Host "Rebuilding ui-tui bundle..."
      Push-Location (Join-Path $AgentDir "ui-tui")
      try {
        & $NodeBin ..\scripts\build\tui.mjs | Out-Null
        if ($LASTEXITCODE -eq 0) {
          Write-Host "OK ui-tui rebuilt ($AgentDir\ui-tui\dist\entry.js)"
        } else {
          Write-Warning "ui-tui rebuild failed — run manually: pnpm --dir $AgentDir\ui-tui run build"
        }
      } finally {
        Pop-Location
      }
    } else {
      Write-Host "NOTE: pre-built ui-tui\dist detected — rebuild ui-tui if you use the Ink TUI bundle."
    }
  }
}

$Src = $null
$TmpWork = Join-Path ([System.IO.Path]::GetTempPath()) ("olympus-" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $TmpWork | Out-Null
if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot "skins"))) {
  $Src = $PSScriptRoot
}

try {
  if (-not $Src) {
    if ($RepoUrl -like "*__OWNER__*") {
      throw "Replace __OWNER__ with the GitHub repository owner before remote install (or set OLYMPUS_REPO_URL)."
    }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
      throw "git is required for remote installation."
    }
    Write-Host "Cloning $RepoUrl ..."
    git clone --depth 1 -q $RepoUrl (Join-Path $TmpWork "repo")
    $Src = Join-Path $TmpWork "repo\olympus"
  }

  Write-Host "Source: $Src"
  Write-Host "Hermes home: $HermesHome  •  skin to activate: $Skin"

  Invoke-Step "mkdir $SkinsDir" { New-Item -ItemType Directory -Force -Path $SkinsDir | Out-Null }
  $Stamp = Get-Date -Format "yyyyMMdd-HHmmss"

  $DstAssets = Join-Path $SkinsDir "assets"
  $DstSounds = Join-Path $DstAssets "sounds"
  $DefaultHermes = (Join-Path $HOME ".hermes").TrimEnd("\", "/")
  $ShouldRewrite = ($HermesHome -ne $DefaultHermes)
  $TargetPrefix = ($DstAssets -replace "\\", "/") + "/"

  Install-RenderedFile (Join-Path $Src "skins\hermes-olympus.yaml") (Join-Path $SkinsDir "hermes-olympus.yaml") $Stamp $TargetPrefix $ShouldRewrite

  Invoke-Step "copy PNG assets -> $DstAssets" {
    New-Item -ItemType Directory -Force -Path $DstAssets | Out-Null
    Copy-Item (Join-Path $Src "skins\assets\*.png") $DstAssets -Force
  }
  Invoke-Step "copy WAV sounds -> $DstSounds" {
    New-Item -ItemType Directory -Force -Path $DstSounds | Out-Null
    Copy-Item (Join-Path $Src "skins\assets\sounds\*") $DstSounds -Force
  }

  if (-not $NoKitty) {
    if (Test-Path $KittyDir) {
      Install-RenderedFile (Join-Path $Src "kitty\$Skin.conf") (Join-Path $KittyDir "$Skin.conf") $Stamp $TargetPrefix $ShouldRewrite
      $KittyMain = Join-Path $KittyDir "kitty.conf"
      if ((Test-Path $KittyMain) -and (Select-String -Path $KittyMain -Pattern "include\s+.*$Skin\.conf" -Quiet)) {
        Write-Host "OK Kitty palette ready (already included in $KittyMain)"
      } else {
        Write-Host "Kitty palette (manual, once): add to $KittyMain ->  include $KittyDir\$Skin.conf"
      }
    } else {
      Write-Host "NOTE: Kitty config dir $KittyDir not found — skipping palette copy."
    }
  }

  $Agent = if ($env:HERMES_AGENT_DIR) {
    $env:HERMES_AGENT_DIR
  } elseif (Test-Path (Join-Path $HermesHome "hermes-agent")) {
    Join-Path $HermesHome "hermes-agent"
  } elseif (Test-Path (Join-Path $HOME "hermes-agent")) {
    Join-Path $HOME "hermes-agent"
  } else {
    Join-Path $HermesHome "hermes-agent"
  }

  $PatchApplied = $false
  $TuiChanged = $false
  if (-not $NoCore) {
    $PatchFile = Join-Path $Src "core\patches\olympus-core.patch"
    $IsGit = $false
    if ((Get-Command git -ErrorAction SilentlyContinue) -and (Test-Path $Agent)) {
      git -C $Agent rev-parse --is-inside-work-tree 2>$null | Out-Null
      if ($LASTEXITCODE -eq 0) { $IsGit = $true }
    }
    if ($IsGit) {
      Write-Host "Core: patching Hermes checkout at $Agent"
      $HeadNow = (git -C $Agent rev-parse HEAD 2>$null)
      if ($HeadNow -and ($HeadNow -ne $PatchBase)) {
        Write-Host "NOTE: checkout HEAD $HeadNow != patch base $PatchBase — using --3way / per-file fallback if needed."
      }
      if ($DryRun) {
        Write-Host "  [dry-run] git -C $Agent apply $PatchFile"
      } else {
        git -C $Agent apply -R --check $PatchFile 2>$null
        if ($LASTEXITCODE -eq 0) {
          Write-Host "OK core patch already applied"
          $PatchApplied = $true
          $TuiChanged = $true
        } else {
          git -C $Agent apply --check $PatchFile 2>$null
          if ($LASTEXITCODE -eq 0) {
            git -C $Agent apply $PatchFile
            Write-Host "OK core patch applied"
            $PatchApplied = $true
            $TuiChanged = $true
          } else {
            # Per-file resilient fallback
            $Parts = Split-GitPatch $PatchFile (Join-Path $TmpWork "parts")
            $Applied = 0; $Already = 0; $Skipped = 0
            $EventsApplied = $false; $ContractsNeedGen = $false
            $Failed = New-Object System.Collections.Generic.List[string]
            foreach ($part in $Parts) {
              $Header = (Get-Content $part -TotalCount 1)
              if ($Header -notmatch '^diff --git a/\S+ b/(.+)$') { continue }
              $Target = $Matches[1].Trim()
              $IsNew = Select-String -Path $part -Pattern '^new file mode ' -Quiet
              $IsGen = ($Target -like 'apps/shared/src/gateway-contract.*')

              git -C $Agent apply -R --check $part 2>$null
              if ($LASTEXITCODE -eq 0) { $Already++; continue }

              $TargetFull = Join-Path $Agent ($Target -replace '/', [System.IO.Path]::DirectorySeparatorChar)
              if ($IsNew -and (Test-Path $TargetFull)) {
                git -C $Agent ls-files --error-unmatch $Target 2>$null | Out-Null
                if ($LASTEXITCODE -eq 0) {
                  $Skipped++; $Failed.Add("$Target(tracked)"); continue
                }
                $OldBytes = [System.IO.File]::ReadAllBytes($TargetFull)
                Remove-Item -Force $TargetFull
                git -C $Agent apply $part 2>$null
                if ($LASTEXITCODE -eq 0) {
                  $NewBytes = [System.IO.File]::ReadAllBytes($TargetFull)
                  if (([System.BitConverter]::ToString($OldBytes)) -eq ([System.BitConverter]::ToString($NewBytes))) {
                    $Already++
                  } else {
                    $Applied++
                    if ($Target -like 'ui-tui/*' -or $Target -like 'apps/shared/*') { $TuiChanged = $true }
                  }
                } else {
                  [System.IO.File]::WriteAllBytes($TargetFull, $OldBytes)
                  $Skipped++; $Failed.Add($Target)
                }
                continue
              }
              if (-not $IsNew) {
                $Dirty = git -C $Agent status --porcelain -- $Target 2>$null
                if ($Dirty) { $Skipped++; $Failed.Add("$Target(dirty)"); continue }
              }

              git -C $Agent apply --check $part 2>$null
              if ($LASTEXITCODE -eq 0) {
                git -C $Agent apply $part 2>$null
                if ($LASTEXITCODE -eq 0) {
                  $Applied++
                  if ($Target -eq 'tui_gateway/contracts/events.py') { $EventsApplied = $true }
                  if ($Target -like 'ui-tui/*' -or $Target -like 'apps/shared/*') { $TuiChanged = $true }
                  continue
                }
              }

              git -C $Agent apply --3way $part 2>$null
              if ($LASTEXITCODE -eq 0) {
                git -C $Agent reset -q -- $Target 2>$null
                $Applied++
                if ($Target -eq 'tui_gateway/contracts/events.py') { $EventsApplied = $true }
                if ($Target -like 'ui-tui/*' -or $Target -like 'apps/shared/*') { $TuiChanged = $true }
              } else {
                if ($IsNew) {
                  git -C $Agent reset -q -- $Target 2>$null
                  Remove-Item -Force -ErrorAction SilentlyContinue $TargetFull
                } else {
                  git -C $Agent reset -q -- $Target 2>$null
                  git -C $Agent checkout -q -- $Target 2>$null
                }
                if ($IsGen) { $ContractsNeedGen = $true } else { $Skipped++; $Failed.Add($Target) }
              }
            }

            $GenScript = Join-Path $Agent "scripts\gen_gateway_contracts.py"
            if ($ContractsNeedGen -and $EventsApplied -and (Test-Path $GenScript)) {
              $PyBin = $null
              foreach ($py in @((Join-Path $Agent ".venv\Scripts\python.exe"), (Join-Path $HermesHome ".venv\Scripts\python.exe"))) {
                if (Test-Path $py) { $PyBin = $py; break }
              }
              if (-not $PyBin) { $PyCmd = Get-Command python -ErrorAction SilentlyContinue; if ($PyCmd) { $PyBin = $PyCmd.Source } }
              if ($PyBin) {
                & $PyBin $GenScript 2>$null | Out-Null
                if ($LASTEXITCODE -eq 0) { $Applied++; $TuiChanged = $true }
              }
            }

            if ($Applied -gt 0 -or $Already -gt 0) {
              $PatchApplied = $true
              Write-Host "OK core patch (applied: $Applied, already: $Already, skipped: $Skipped)"
              if ($Failed.Count -gt 0) {
                Write-Host ("NOTE: skipped files (upstream drifted or locally modified): " + ($Failed -join ", "))
              }
            } else {
              Write-Warning "Core patch could not apply cleanly; checkout left untouched (colours/branding tier active)."
            }
          }
        }
        if ($PatchApplied) {
          Copy-Item $PatchFile (Join-Path $SkinsDir ".olympus-core.patch") -Force -ErrorAction SilentlyContinue
          Rebuild-TuiIfNeeded $Agent $HermesHome
        }
      }
    } else {
      Write-Host "WARN: no Hermes git checkout at $Agent — skins installed anyway (colours/branding only)."
    }
  }

  $HermesBin = $null
  $HermesCmd = Get-Command hermes -ErrorAction SilentlyContinue
  if ($HermesCmd) {
    $HermesBin = $HermesCmd.Source
  } else {
    foreach ($cand in @(
      (Join-Path $HOME ".local\bin\hermes.exe"),
      (Join-Path $HermesHome ".venv\Scripts\hermes.exe"),
      (Join-Path $Agent ".venv\Scripts\hermes.exe")
    )) {
      if (Test-Path $cand) { $HermesBin = $cand; break }
    }
  }

  if ($DryRun) {
    Write-Host "  [dry-run] $(if ($HermesBin) { $HermesBin } else { 'hermes' }) config set display.skin $Skin"
  } elseif ($HermesBin) {
    & $HermesBin config set display.skin $Skin
    if ($LASTEXITCODE -eq 0) {
      Write-Host "OK active skin: $Skin"
    } else {
      Write-Warning "'$HermesBin config set display.skin $Skin' failed — set display.skin: $Skin in $HermesHome\config.yaml."
    }
  } else {
    Write-Host "NOTE: 'hermes' not found on PATH — activate manually via:"
    Write-Host "      hermes config set display.skin $Skin"
    Write-Host "      (or add 'display: { skin: $Skin }' to $HermesHome\config.yaml)"
  }

  Write-Host ""
  if ($DryRun) {
    Write-Host "Dry-run complete (=^･ω･^=)  No files were modified."
  } else {
    Write-Host "Done (=^･ω･^=)  Start a NEW hermes session to see Olympus."
    Write-Host "Note: after a future 'hermes update', re-run install.ps1 to re-apply core hooks + rebuild TUI."
    Write-Host "Switch anytime in Hermes:  /skin $Skin   •   Undo: pwsh olympus/uninstall.ps1 -RevertCore"
  }
} finally {
  if ($TmpWork -and (Test-Path $TmpWork)) {
    Remove-Item -Recurse -Force $TmpWork -ErrorAction SilentlyContinue
  }
}
