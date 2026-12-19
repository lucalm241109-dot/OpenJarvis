#requires -Version 5.1
<#
NEXO Engine setup for a personal Windows PC.
Run this from your own clone of lucalm241109-dot/OpenJarvis.
It installs local dependencies with confirmation and starts a loopback-only API.
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
Set-Location $RepoRoot

function Refresh-UserPath {
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $env:Path = "$machinePath;$userPath;$env:USERPROFILE\.local\bin;$env:USERPROFILE\.cargo\bin"
}

function Confirm-Install([string]$Message) {
    $answer = Read-Host "$Message [S/n]"
    return [string]::IsNullOrWhiteSpace($answer) -or $answer.Trim().ToLowerInvariant() -eq "s"
}

function Require-Winget {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw "No encuentro winget. Instala App Installer desde Microsoft Store o instala Ollama/eSpeak NG desde sus sitios oficiales y vuelve a ejecutar este script."
    }
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "       CONFIGURADOR DE NEXO ENGINE" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Este instalador prepara el motor local en este PC."
Write-Host "No instales esto en un ordenador del instituto o gestionado por otra persona sin permiso."
Write-Host ""

# 1. uv
if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
    if (-not (Confirm-Install "No encuentro uv. ¿Instalar el gestor oficial de Python?")) {
        throw "Instala uv desde https://docs.astral.sh/uv/getting-started/installation/ y vuelve a ejecutar el script."
    }
    Invoke-RestMethod https://astral.sh/uv/install.ps1 | Invoke-Expression
    Refresh-UserPath
}
if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
    throw "uv no aparece en PATH. Cierra y vuelve a abrir PowerShell y ejecuta el instalador otra vez."
}

# 2. Rust toolchain required by OpenJarvis' local storage extension
if (-not (Get-Command rustc -ErrorAction SilentlyContinue) -or -not (Get-Command cargo -ErrorAction SilentlyContinue)) {
    if (-not (Confirm-Install "No encuentro Rust. ¿Instalar el toolchain oficial de Rust?")) {
        throw "Rust es necesario para compilar el motor. Instálalo desde https://rustup.rs/ y vuelve a ejecutar el script."
    }
    $rustInstaller = Join-Path $env:TEMP "rustup-init.exe"
    Invoke-WebRequest -Uri "https://win.rustup.rs" -OutFile $rustInstaller
    Start-Process -FilePath $rustInstaller -ArgumentList @("-y", "--profile", "minimal") -Wait
    Refresh-UserPath
}
if (-not (Get-Command rustc -ErrorAction SilentlyContinue)) {
    throw "Rust no está disponible todavía. Reinicia PowerShell y vuelve a ejecutar este script."
}

# 3. Ollama
$ollamaCommand = Get-Command ollama -ErrorAction SilentlyContinue
if (-not $ollamaCommand) {
    Require-Winget
    if (-not (Confirm-Install "No encuentro Ollama. ¿Instalarlo mediante winget?")) {
        throw "Instala Ollama desde https://ollama.com/download y vuelve a ejecutar el script."
    }
    winget install --exact --id Ollama.Ollama --accept-package-agreements --accept-source-agreements
    Refresh-UserPath
    $ollamaCommand = Get-Command ollama -ErrorAction SilentlyContinue
}
if (-not $ollamaCommand) {
    $candidate = Join-Path $env:LOCALAPPDATA "Programs\Ollama\ollama.exe"
    if (Test-Path $candidate) { $ollamaCommand = Get-Item $candidate }
}
if (-not $ollamaCommand) {
    throw "No encuentro ollama.exe después de instalarlo. Reinicia PowerShell y vuelve a ejecutar el script."
}
$OllamaPath = if ($ollamaCommand -is [System.IO.FileInfo]) { $ollamaCommand.FullName } else { $ollamaCommand.Source }
if ([string]::IsNullOrWhiteSpace($OllamaPath)) { $OllamaPath = $ollamaCommand.Definition }

# Start Ollama if its local API is not already running.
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
    throw "Ollama no responde en http://127.0.0.1:11434. Abre Ollama, comprueba su estado y vuelve a ejecutar este script."
}

# 4. eSpeak NG is the phonemizer dependency used by Kokoro's Spanish voice.
$espeakCommand = Get-Command espeak-ng -ErrorAction SilentlyContinue
if (-not $espeakCommand) {
    Require-Winget
    if (Confirm-Install "Kokoro necesita eSpeak NG para la voz española. ¿Instalarlo?") {
        winget install --exact --id eSpeak-NG.eSpeak-NG --accept-package-agreements --accept-source-agreements
        Refresh-UserPath
        $espeakCommand = Get-Command espeak-ng -ErrorAction SilentlyContinue
    }
}
if (-not $espeakCommand) {
    Write-Warning "No encuentro espeak-ng. El chat y Whisper pueden funcionar, pero la voz Kokoro en español no estará completa hasta instalar eSpeak NG."
}

# 5. Python dependencies and Rust extension
Write-Host ""
Write-Host "Instalando el motor y los componentes locales. La descarga puede ocupar varios GB." -ForegroundColor Yellow
if (-not (Confirm-Install "¿Continuar con la instalación de dependencias?")) {
    throw "Instalación cancelada."
}
& uv sync --python 3.12 --extra desktop --extra voice --extra channel-gmail --extra tools-search --extra dev
if ($LASTEXITCODE -ne 0) { throw "uv sync ha fallado. Revisa el error anterior." }

Push-Location (Join-Path $RepoRoot "rust")
try {
    & uv run --python 3.12 maturin develop -m crates/openjarvis-python/Cargo.toml
    if ($LASTEXITCODE -ne 0) {
        throw "No se pudo compilar la extensión Rust. Puede faltar el compilador C++ de Visual Studio Build Tools."
    }
} finally {
    Pop-Location
}

# 6. Preserve any previous personal config before creating/updating it.
$configPath = Join-Path $env:USERPROFILE ".openjarvis\config.toml"
if (Test-Path $configPath) {
    $backupPath = "$configPath.before-nexo-$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
    Copy-Item $configPath $backupPath
    Write-Host "Copia de seguridad guardada en: $backupPath"
    if (Confirm-Install "¿Volver a detectar el hardware y seleccionar un modelo Ollama recomendado? La configuración actual ya está respaldada.") {
        & uv run --python 3.12 jarvis init --engine ollama --force --no-download --no-analytics
        if ($LASTEXITCODE -ne 0) { throw "No se pudo regenerar config.toml. Revisa la salida de jarvis init." }
    }
} else {
    & uv run --python 3.12 jarvis init --engine ollama --force --no-download --no-analytics
    if ($LASTEXITCODE -ne 0) { throw "No se pudo crear config.toml. Revisa la salida de jarvis init." }
}

# 7. Apply NEXO persona, safe tool allowlist, local memory, Spanish speech, CORS and API key.
$configOutput = & uv run --python 3.12 python (Join-Path $RepoRoot "scripts\nexo\configure_nexo.py")
if ($LASTEXITCODE -ne 0) { throw "No se pudo configurar NEXO. Revisa la salida anterior." }
$configOutput | ForEach-Object {
    if ($_ -notmatch "^API_KEY=") { Write-Host $_ }
}
$keyLine = $configOutput | Where-Object { $_ -match "^API_KEY=" } | Select-Object -First 1
$modelLine = $configOutput | Where-Object { $_ -match "^MODEL=" } | Select-Object -First 1
if (-not $keyLine) { throw "El configurador no ha devuelto la clave local." }
$ApiKey = ($keyLine -replace "^API_KEY=", "").Trim()
$Model = if ($modelLine) { ($modelLine -replace "^MODEL=", "").Trim() } else { "qwen3:0.6b" }
if ([string]::IsNullOrWhiteSpace($Model)) { $Model = "qwen3:0.6b" }

# 8. Download the hardware-recommended model. The init step chose the model using local hardware detection.
Write-Host ""
Write-Host "Modelo seleccionado: $Model" -ForegroundColor Cyan
$installedModels = @()
try {
    $installedModels = (Invoke-RestMethod -Uri "http://127.0.0.1:11434/api/tags" -TimeoutSec 5).models
} catch {}
$modelAlreadyInstalled = @($installedModels | Where-Object { $_.name -eq $Model }).Count -gt 0
if ($modelAlreadyInstalled) {
    Write-Host "El modelo $Model ya está instalado."
} elseif (Confirm-Install "¿Descargar este modelo en Ollama ahora?") {
    & $OllamaPath pull $Model
    if ($LASTEXITCODE -ne 0) { throw "La descarga del modelo ha fallado. Puedes reintentarlo con: ollama pull $Model" }
} else {
    Write-Warning "El motor no responderá con IA hasta descargar el modelo: ollama pull $Model"
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "NEXO ENGINE CONFIGURADO" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host "Dirección local: http://localhost:8000"
Write-Host ""
Write-Host "CLAVE API LOCAL (no la publiques ni la envíes a nadie):" -ForegroundColor Yellow
Write-Host $ApiKey -ForegroundColor Yellow
Write-Host ""
Write-Host "Abre https://nexo-2-0-rho.vercel.app > Ajustes > Conexión."
Write-Host "Deja Dirección API vacía y pega la clave anterior en Clave local."
Write-Host "Vuelve a Inicio y pulsa Conectar motor local; permite el acceso de red local de Chrome."
Write-Host "Mantén esta ventana abierta mientras uses NEXO."
Write-Host ""
Write-Host "Iniciando NEXO Engine en localhost:8000..." -ForegroundColor Cyan
& (Join-Path $PSScriptRoot "start-windows.ps1")
if ($LASTEXITCODE -ne 0) { throw "El servidor NEXO se ha detenido con un error." }
