# Starts the server (in Docker), then opens the to-do app. Builds the app the first time.
# Use  .\start.ps1 -Rebuild  after changing any code.
param([switch]$Rebuild)
$ErrorActionPreference = 'Stop'
# Flutter's build breaks if the drive letter changes between c: and C:.
$root = $PSScriptRoot.Substring(0, 1).ToUpper() + $PSScriptRoot.Substring(1)
Set-Location $root

function Assert-Success([string]$Message) {
    if ($LASTEXITCODE -ne 0) { throw $Message }
}

if (-not (Test-Path .env)) {
    $bytes = New-Object byte[] 24
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($bytes)
    $password = -join ($bytes | ForEach-Object { $_.ToString('x2') })
    [IO.File]::WriteAllText("$root\.env", "DB_PASSWORD=$password`n")
}

if ($Rebuild) { docker compose up -d --build } else { docker compose up -d }
Assert-Success 'The server did not start. Open Docker Desktop, wait until it is running, then try again.'

$ready = $false
foreach ($attempt in 1..60) {
    try {
        Invoke-WebRequest http://127.0.0.1:5080/health -UseBasicParsing -TimeoutSec 2 | Out-Null
        $ready = $true
        break
    } catch { Start-Sleep -Seconds 1 }
}
if (-not $ready) { throw 'The server is not answering. Run "docker compose logs api" to see why.' }

$exe = "$root\app\build\windows\x64\runner\Release\todo_app.exe"
if ($Rebuild -or -not (Test-Path $exe)) {
    Push-Location app
    try {
        flutter build windows --release
        Assert-Success 'The app could not be built.'
    } finally { Pop-Location }
}
Start-Process $exe
