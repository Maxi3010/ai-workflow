# =====================================================================
#  ai-workflow  |  Schritt 1: Windows vorbereiten (WSL2 + Ubuntu)
#
#  Ausführen in einer PowerShell ALS ADMINISTRATOR:
#    Set-ExecutionPolicy -Scope Process Bypass -Force
#    .\setup\01-windows.ps1
#
#  Danach: Neustart -> Ubuntu öffnen -> setup/02-wsl.sh ausführen.
# =====================================================================

$ErrorActionPreference = "Stop"

function Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Ok($msg)   { Write-Host "    OK  $msg" -ForegroundColor Green }
function Warn($msg) { Write-Host "    !!  $msg" -ForegroundColor Yellow }

# --- Admin-Check ------------------------------------------------------
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Warn "Bitte PowerShell als Administrator starten (Rechtsklick -> 'Als Administrator ausführen')."
    exit 1
}

# --- 1. WSL2 + Ubuntu -------------------------------------------------
Step "WSL2 + Ubuntu"
$distros = (wsl.exe --list --quiet 2>$null) -replace "`0", "" | Where-Object { $_ -ne "" }
if ($distros -match "Ubuntu") {
    Ok "Ubuntu ist bereits installiert ($($distros -join ', '))"
    wsl.exe --set-default-version 2 | Out-Null
} else {
    wsl.exe --install -d Ubuntu
    Ok "WSL2 + Ubuntu werden installiert (Neustart nötig)"
}

# --- 2. Windows Terminal (Tabs, Splits, gute Schrift) ----------------
Step "Windows Terminal"
if (Get-Command wt.exe -ErrorAction SilentlyContinue) {
    Ok "Windows Terminal ist vorhanden"
} else {
    winget install --id Microsoft.WindowsTerminal -e --accept-source-agreements --accept-package-agreements
    Ok "Windows Terminal installiert"
}

# --- 3. Nerd Font für schöne tmux-Statusleiste (optional) ------------
Step "Schrift (JetBrains Mono)"
winget install --id JetBrains.JetBrainsMono -e --accept-source-agreements --accept-package-agreements 2>$null
if ($LASTEXITCODE -eq 0) { Ok "JetBrains Mono installiert" } else { Warn "Schrift übersprungen (optional)" }

# --- 4. .wslconfig: genug RAM für ~5 parallele Agenten ---------------
Step ".wslconfig"
$wslconfig = Join-Path $env:USERPROFILE ".wslconfig"
if (Test-Path $wslconfig) {
    Warn ".wslconfig existiert bereits - nicht überschrieben ($wslconfig)"
} else {
@"
[wsl2]
memory=8GB
processors=4
# Ports aus WSL sind unter localhost in Windows erreichbar (z. B. Dev-Server)
networkingMode=mirrored
"@ | Set-Content -Encoding ASCII $wslconfig
    Ok ".wslconfig angelegt (8 GB RAM, 4 Kerne, mirrored networking)"
}

# --- 5. Zuklappen am Netzteil: weiterarbeiten statt Standby (optional) ---
# Nur im Netzbetrieb (AC). Im Akkubetrieb bleibt Zuklappen = Standby.
Step "Zuklappen am Netzteil"
$answer = Read-Host "    Sollen lokale Agenten weiterlaufen, wenn du den Laptop am Netzteil zuklappst? (j/n)"
if ($answer -match '^(j|y)') {
    powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0
    powercfg /setactive SCHEME_CURRENT
    Ok "Zuklappen am Netzteil: nichts unternehmen (rückgängig in den Energieoptionen)"
} else {
    Ok "Unverändert. Für Arbeit im Standby: ai cloud"
}

Write-Host ""
Write-Host "Fertig mit Schritt 1." -ForegroundColor Green
Write-Host "  1) Rechner neu starten (falls WSL frisch installiert wurde)"
Write-Host "  2) 'Ubuntu' aus dem Startmenü öffnen, Benutzer + Passwort anlegen"
Write-Host "  3) Im Ubuntu-Terminal:"
Write-Host "       git clone https://github.com/Maxi3010/ai-workflow.git ~/projects/ai-workflow"
Write-Host "       bash ~/projects/ai-workflow/setup/02-wsl.sh"
