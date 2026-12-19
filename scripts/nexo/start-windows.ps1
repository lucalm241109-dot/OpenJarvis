#requires -Version 5.1
<#
Start the already-configured local NEXO Engine on Windows.
This script does not install dependencies or change credentials.
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
Set-Location $RepoRoot

if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
    throw "No encuentro uv. Ejecuta primero scripts/nexo/setup-windows.ps1."
}
if (-not (Test-Path (Join-Path $env:USERPROFILE ".openjarvis\config.toml"))) {
    throw "No existe la configuración local. Ejecuta primero scripts/nexo/setup-windows.ps1."
}

$ollamaCommand = Get-Command ollama -ErrorAction SilentlyContinue
if (-not $ollamaCommand) {
    $candidate = Join-Path $env:LOCALAPPDATA "Programs\Ollama\ollama.exe"
    if (Test-Path $candidate) { $ollamaCommand = Get-Item $candidate }
}
if (-not $ollamaCommand) {
    throw "No encuentro Ollama. Ejecuta primero scripts/nexo/setup-windows.ps1."
}
$OllamaPath = if ($ollamaCommand -is [System.IO.FileInfo]) { $ollamaCommand.FullName } else { $ollamaCommand.Source }
if ([string]::IsNullOrWhiteSpace($OllamaPath)) { $OllamaPath = $ollamaCommand.Definition }

$serverAlreadyRunning = $false
try {
    Invoke-RestMethod -Uri "http://127.0.0.1:8000/health" -TimeoutSec 2 | Out-Null
    $serverAlreadyRunning = $true
} catch {}
if ($serverAlreadyRunning) {
    Write-Host "NEXO Engine ya está activo en http://localhost:8000" -ForegroundColor Green
    return
}

$ollamaReady = $false
try {
    Invoke-RestMethod -Uri "http://127.0.0.1:11434/api/tags" -TimeoutSec 3 | Out-Null
    $ollamaReady = $true
} catch {}
if (-not $ollamaReady) {
    Start-Process -FilePath $OllamaPath -ArgumentList "serve" -WindowStyle Hidden
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Seconds 2
        try {
            Invoke-RestMethod -Uri "http://127.0.0.1:11434/api/tags" -TimeoutSec 3 | Out-Null
            $ollamaReady = $true
            break
        } catch {}
    }
}
if (-not $ollamaReady) {
    throw "Ollama no responde en http://127.0.0.1:11434."
}

Write-Host "Iniciando NEXO Engine en http://localhost:8000. Mantén esta ventana abierta." -ForegroundColor Cyan
& uv run --python 3.12 jarvis serve --host 127.0.0.1 --port 8000
if ($LASTEXITCODE -ne 0) { throw "NEXO Engine se ha detenido con un error." }
