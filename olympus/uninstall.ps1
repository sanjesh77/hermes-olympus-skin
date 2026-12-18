<#
.SYNOPSIS
  Remove the Hermes Olympus skin, art/sounds, and Kitty palette (v1.1.0, keeps backups).
.PARAMETER RevertCore
  Also reverse olympus-core.patch from ~/.hermes/hermes-agent (or $env:HERMES_AGENT_DIR).
#>
[CmdletBinding()]
param(
  [switch]$RevertCore
)

$ErrorActionPreference = "Stop"

$HermesHome = (if ($env:HERMES_HOME) { $env:HERMES_HOME } else { Join-Path $HOME ".hermes" }).TrimEnd("\", "/")
$SkinsDir = Join-Path $HermesHome "skins"
$KittyBase = if ($env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME } else { Join-Path $HOME ".config" }
$KittyDir = Join-Path $KittyBase "kitty"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$PatchCopy = $null
if ($PSScriptRoot) {
  $Cand = Join-Path $PSScriptRoot "core\patches\olympus-core.patch"
  if (Test-Path $Cand) { $PatchCopy = $Cand }
}
if (-not $PatchCopy) {
  $Saved = Join-Path $SkinsDir ".olympus-core.patch"
  if (Test-Path $Saved) { $PatchCopy = $Saved }
}

Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $SkinsDir "hermes-olympus.yaml")
Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $SkinsDir ".olympus-core.patch")
foreach ($png in @("hermes-olympus-cat.png", "hermes-olympus-logo.png", "hermes-olympus-sleeping-cat.png")) {
  Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $SkinsDir "assets\$png")
}
Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $SkinsDir "assets\sounds\olympus-*.wav")
Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $SkinsDir "assets\sounds\SOURCES-purr.txt")
Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $KittyDir "hermes-olympus.conf")

foreach ($dir in @((Join-Path $SkinsDir "assets\sounds"), (Join-Path $SkinsDir "assets"))) {
  if ((Test-Path $dir) -and ((Get-ChildItem $dir -Force | Measure-Object).Count -eq 0)) {
    Remove-Item -Force $dir
  }
}

if ($RevertCore) {
  $Agent = if ($env:HERMES_AGENT_DIR) { $env:HERMES_AGENT_DIR } else { Join-Path $HermesHome "hermes-agent" }
  $TuiReverted = $false
  if ($PatchCopy -and (Test-Path $PatchCopy) -and (Get-Command git -ErrorAction SilentlyContinue) -and (Test-Path $Agent)) {
    git -C $Agent apply -R --check $PatchCopy 2>$null
    if ($LASTEXITCODE -eq 0) {
      git -C $Agent apply -R $PatchCopy
      $TuiReverted = $true
      Write-Host "OK core patch reversed from $Agent"
    } else {
      $Tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("olympus-rev-" + [System.Guid]::NewGuid().ToString("N"))
      New-Item -ItemType Directory -Path $Tmp | Out-Null
      try {
        $Lines = [System.IO.File]::ReadAllLines($PatchCopy, $Utf8NoBom)
        $Buf = New-Object System.Collections.Generic.List[string]
        $Parts = New-Object System.Collections.Generic.List[string]
        $Idx = 0
        foreach ($line in $Lines) {
          if ($line -match '^diff --git ' -and $Buf.Count -gt 0) {
            $Idx++; $F = Join-Path $Tmp ("{0:D3}.patch" -f $Idx)
            [System.IO.File]::WriteAllText($F, (($Buf -join "`n") + "`n"), $Utf8NoBom)
            $Parts.Add($F); $Buf.Clear()
          }
          if ($line -match '^diff --git ' -or $Buf.Count -gt 0) { $Buf.Add($line) }
        }
        if ($Buf.Count -gt 0) {
          $Idx++; $F = Join-Path $Tmp ("{0:D3}.patch" -f $Idx)
          [System.IO.File]::WriteAllText($F, (($Buf -join "`n") + "`n"), $Utf8NoBom)
          $Parts.Add($F)
        }
        $Rev = 0
        foreach ($part in $Parts) {
          $Header = (Get-Content $part -TotalCount 1)
          if ($Header -notmatch '^diff --git a/\S+ b/(.+)$') { continue }
          $Target = $Matches[1].Trim()
          $Dirty = git -C $Agent status --porcelain -- $Target 2>$null
          if (-not $Dirty) { continue }
          git -C $Agent apply -R --check $part 2>$null
          if ($LASTEXITCODE -eq 0) {
            git -C $Agent apply -R $part 2>$null
            if ($LASTEXITCODE -eq 0) { $Rev++; if ($Target -like 'ui-tui/*' -or $Target -like 'apps/shared/*') { $TuiReverted = $true }; continue }
          }
          $TargetFull = Join-Path $Agent ($Target -replace '/', [System.IO.Path]::DirectorySeparatorChar)
          $OrigBak = Join-Path $Tmp "orig.bak"
          if (Test-Path $TargetFull) { Copy-Item $TargetFull $OrigBak -Force }
          git -C $Agent apply -R --3way $part 2>$null
          if ($LASTEXITCODE -eq 0) {
            git -C $Agent reset -q -- $Target 2>$null
            $Rev++; if ($Target -like 'ui-tui/*' -or $Target -like 'apps/shared/*') { $TuiReverted = $true }
          } else {
            git -C $Agent reset -q -- $Target 2>$null
            if (Test-Path $OrigBak) { Move-Item -Force $OrigBak $TargetFull }
          }
          Remove-Item -Force -ErrorAction SilentlyContinue $OrigBak
        }
        Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $Agent "hermes_cli\skin_sounds.py")
        Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $Agent "ui-tui\src\lib\bannerImage.ts")
        if ($Rev -gt 0) { Write-Host "OK core patch reversed from $Agent ($Rev files)" } else { Write-Host "NOTE: core patch not applied at $Agent." }
      } finally {
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $Tmp
      }
    }
    if ($TuiReverted -and (Test-Path (Join-Path $Agent "ui-tui\dist")) -and (Test-Path (Join-Path $Agent "ui-tui\node_modules\esbuild"))) {
      $NodeBin = $null
      $ToolsDir = Join-Path $HermesHome "tools"
      if (Test-Path $ToolsDir) {
        $NodeBin = Get-ChildItem -Path $ToolsDir -Directory -Filter "node-*" -ErrorAction SilentlyContinue |
          ForEach-Object { Join-Path $_.FullName "node.exe"; Join-Path $_.FullName "bin\node.exe"; Join-Path $_.FullName "bin\node" } |
          Where-Object { Test-Path $_ } | Select-Object -First 1
      }
      if (-not $NodeBin) { $NodeCmd = Get-Command node -ErrorAction SilentlyContinue; if ($NodeCmd) { $NodeBin = $NodeCmd.Source } }
      if ($NodeBin) {
        Push-Location (Join-Path $Agent "ui-tui")
        try { & $NodeBin ..\scripts\build\tui.mjs | Out-Null; if ($LASTEXITCODE -eq 0) { Write-Host "OK ui-tui rebuilt" } } finally { Pop-Location }
      }
    }
  } else {
    Write-Host "NOTE: could not find Hermes git checkout at $Agent or patch file; skipping -RevertCore."
  }
}

$Cfg = Join-Path $HermesHome "config.yaml"
if ((Test-Path $Cfg) -and (Select-String -Path $Cfg -Pattern "^\s*skin:\s*['""]?hermes-olympus['""]?\s*$" -Quiet)) {
  $HermesCmd = Get-Command hermes -ErrorAction SilentlyContinue
  if ($HermesCmd) {
    & $HermesCmd.Source config set display.skin default 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-Host "OK display.skin reset to default" }
  }
}

Write-Host "Olympus skin removed."
