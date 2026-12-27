param(
    [string]$NsisPath = ""
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$ProjectRoot = Split-Path -Parent $ScriptDir
$WindowsBuildDir = Join-Path $ProjectRoot "build\windows"
$InstallerDir = Join-Path $ProjectRoot "installer"
$OutputDir = Join-Path $ProjectRoot "build\installer"

$Version = [regex]::Match(
    (Get-Content (Join-Path $ProjectRoot "project.godot") -Raw),
    'config/version="([^"]+)"'
).Groups[1].Value
if (-not $Version) {
    throw "Could not read application/config/version from project.godot."
}

$RequiredFiles = @(
    "EngineBuilder.exe",
    "EngineBuilder.pck",
    "libengine_sim.windows.template_release.x86_64.dll"
)
foreach ($File in $RequiredFiles) {
    $Path = Join-Path $WindowsBuildDir $File
    if (-not (Test-Path $Path)) {
        throw "Missing $Path. Run build_installer.bat and choose Windows Installer to export the Windows build first."
    }
}

if (-not $NsisPath) {
    $NsisCommand = Get-Command makensis -ErrorAction SilentlyContinue
    if ($NsisCommand) {
        $NsisPath = $NsisCommand.Source
    } elseif (Test-Path "${env:ProgramFiles(x86)}\NSIS\makensis.exe") {
        $NsisPath = "${env:ProgramFiles(x86)}\NSIS\makensis.exe"
    }
}
if (-not $NsisPath -or -not (Test-Path $NsisPath)) {
    throw "NSIS (makensis) not found. Install it from https://nsis.sourceforge.io/ or pass -NsisPath."
}

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

Write-Host "Building Engine Builder $Version installer..."
& $NsisPath "/DPRODUCT_VERSION=$Version" (Join-Path $InstallerDir "installer.nsi")
if ($LASTEXITCODE -ne 0) {
    throw "NSIS build failed with exit code $LASTEXITCODE."
}

$OutputFile = Join-Path $OutputDir "EngineBuilder_Setup_$Version.exe"
if (-not (Test-Path $OutputFile)) {
    throw "NSIS completed but the expected installer was not found: $OutputFile"
}
Write-Host "Installer built: $OutputFile"
