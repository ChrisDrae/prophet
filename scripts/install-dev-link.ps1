<#
.SYNOPSIS
    Makes the freshly built "Seer.vst3" visible to Ableton Live (and every other VST3 host).

.DESCRIPTION
    Instead of copying after every build, this script creates a *directory junction* once:

        <Folder>\Seer.vst3
            -> <repo>\build\vs2026\Seer_artefacts\<Configuration>\VST3\Seer.vst3

    A junction is a folder-level redirect. After this, every rebuild is picked up automatically:
    rebuild, then in Live: Preferences > Plug-Ins > Rescan (hold Alt while clicking for a deep rescan).

    <Folder> defaults to the system VST3 folder, C:\Program Files\Common Files\VST3, which is
    write-protected: run the script from an elevated PowerShell for it. A folder of your own, such
    as the custom plug-in folder set in Live's Preferences > Plug-Ins, needs no admin rights. Live
    scans VST3s in its custom folder as well as in the system folder.

    IMPORTANT: Windows locks a DLL while a program has it loaded. Close Live (or at least remove
    every Seer instance and wait a moment) before rebuilding, or the linker will fail
    with "cannot open file ... Seer.vst3".

.EXAMPLE
    # Into Live's custom plug-in folder (no admin rights needed):
    powershell -ExecutionPolicy Bypass -File scripts\install-dev-link.ps1 -Folder E:\VST64

    # Into the system VST3 folder, from an *elevated* PowerShell (Run as Administrator):
    powershell -ExecutionPolicy Bypass -File scripts\install-dev-link.ps1
    powershell -ExecutionPolicy Bypass -File scripts\install-dev-link.ps1 -Configuration Debug
#>
param(
    [ValidateSet('Release', 'Debug')]
    [string]$Configuration = 'Release',
    # always the 64-bit "C:\Program Files\Common Files\VST3" by default
    [string]$Folder = (Join-Path $env:CommonProgramW6432 'VST3')
)

$ErrorActionPreference = 'Stop'

$repo   = Split-Path -Parent $PSScriptRoot
$source = Join-Path $repo "build\vs2026\Seer_artefacts\$Configuration\VST3\Seer.vst3"
$link   = Join-Path $Folder 'Seer.vst3'

if (-not (Test-Path $source)) {
    throw "Build output not found:`n  $source`nBuild first:  cmake --build --preset $($Configuration.ToLower())"
}

$noAccess = "No write access to $Folder. Run this script from an elevated PowerShell (Run as Administrator)."
try {
    if (-not (Test-Path $Folder)) {
        New-Item -ItemType Directory -Path $Folder | Out-Null
    }
    $probe = Join-Path $Folder ".seer-write-test-$PID"
    New-Item -ItemType File -Path $probe | Out-Null
    Remove-Item $probe
}
catch {
    throw $noAccess
}

if (Test-Path $link) {
    $item = Get-Item $link -Force
    if ($item.LinkType -eq 'Junction') {
        # Delete only the junction itself (non-recursive) - never the build output it points to.
        [System.IO.Directory]::Delete($link, $false)
        Write-Host "Removed previous junction: $link"
    }
    else {
        throw "$link exists and is a real folder (an old copy?). Delete it manually, then re-run."
    }
}

New-Item -ItemType Junction -Path $link -Target $source | Out-Null

Write-Host "Linked:`n  $link`n  -> $source"
Write-Host 'Now rescan plug-ins in Ableton Live (Preferences > Plug-Ins > Rescan).'
