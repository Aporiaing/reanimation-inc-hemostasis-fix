[CmdletBinding()]
param(
    [ValidateSet('Status', 'Apply', 'Restore')]
    [string]$Action = 'Status',

    [string]$GameDir,

    [string]$LevelFile
)

$ErrorActionPreference = 'Stop'

# Reanimation Inc. v1.0 (Unity 2018.3.0f2), level0:
# RectTransform path_id=5561 (3DModel/Canvas/Course), m_SizeDelta.y.
$PatchOffset = 1025112 # 0x000FA458, zero-based file offset
$OriginalBytes = [byte[]](0x00, 0x60, 0x55, 0x44) # 853.5f
$PatchedBytes = [byte[]](0x9A, 0x99, 0x4B, 0x42) # 50.9f
$OriginalHash = '77e1b9cc0092e7b6b54a7d9df0e38ee7c440a6bc40f2e99c2799a6355f4dd37c'
$PatchedHash = '07a93e4b677a93e4ef2dc2d3ee9597d70338a88a01e0bfeb1fb65cb8fe0aa21b'

function Get-Sha256 {
    param([Parameter(Mandatory)][string]$Path)
    $algorithm = [System.Security.Cryptography.SHA256]::Create()
    $stream = [System.IO.File]::OpenRead($Path)
    try {
        $digest = $algorithm.ComputeHash($stream)
        return ([System.BitConverter]::ToString($digest) -replace '-', '').ToLowerInvariant()
    } finally {
        $stream.Dispose()
        $algorithm.Dispose()
    }
}

function Get-LevelPathFromGameDir {
    param([Parameter(Mandatory)][string]$Directory)
    return (Join-Path $Directory 'Reanimation inc_Data\level0')
}

function Add-UniqueCandidate {
    param(
        [AllowEmptyCollection()]
        [Parameter(Mandatory)][System.Collections.Generic.List[string]]$List,
        [AllowNull()][string]$Path
    )
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return
    }
    $clean = $Path.Trim().Trim('"') -replace '/', '\'
    if ($clean -and -not $List.Contains($clean)) {
        $List.Add($clean)
    }
}

function Get-SteamLibraryRoots {
    $roots = New-Object 'System.Collections.Generic.List[string]'
    $registryLocations = @(
        @{ Path = 'HKCU:\Software\Valve\Steam'; Name = 'SteamPath' },
        @{ Path = 'HKCU:\Software\Valve\Steam'; Name = 'InstallPath' },
        @{ Path = 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam'; Name = 'InstallPath' },
        @{ Path = 'HKLM:\SOFTWARE\Valve\Steam'; Name = 'InstallPath' }
    )

    foreach ($location in $registryLocations) {
        try {
            $item = Get-ItemProperty -LiteralPath $location.Path -ErrorAction Stop
            $value = $item.($location.Name)
            Add-UniqueCandidate -List $roots -Path $value
        } catch {
            # This registry location is optional.
        }
    }

    # Also try the two most common default Steam locations.
    Add-UniqueCandidate -List $roots -Path 'C:\Program Files (x86)\Steam'
    Add-UniqueCandidate -List $roots -Path 'C:\Program Files\Steam'

    $seedRoots = @($roots)
    foreach ($steamRoot in $seedRoots) {
        $libraryFile = Join-Path $steamRoot 'steamapps\libraryfolders.vdf'
        if (-not (Test-Path -LiteralPath $libraryFile -PathType Leaf)) {
            continue
        }

        try {
            $vdf = Get-Content -LiteralPath $libraryFile -Raw -ErrorAction Stop
        } catch {
            continue
        }

        # Current Steam format: "path" "D:\\SteamLibrary"
        foreach ($match in [regex]::Matches($vdf, '"path"\s+"([^"]+)"', 'IgnoreCase')) {
            $library = [regex]::Replace($match.Groups[1].Value, '\\(.)', '$1')
            Add-UniqueCandidate -List $roots -Path $library
        }

        # Legacy format: "1" "D:\\SteamLibrary"
        foreach ($match in [regex]::Matches($vdf, '(?m)^\s*"\d+"\s+"([^"]+)"\s*$')) {
            $library = [regex]::Replace($match.Groups[1].Value, '\\(.)', '$1')
            Add-UniqueCandidate -List $roots -Path $library
        }
    }

    return $roots
}

function Resolve-LevelFile {
    if (-not [string]::IsNullOrWhiteSpace($LevelFile)) {
        if (-not (Test-Path -LiteralPath $LevelFile -PathType Leaf)) {
            throw "The specified level0 file was not found: $LevelFile"
        }
        return (Resolve-Path -LiteralPath $LevelFile).Path
    }

    if (-not [string]::IsNullOrWhiteSpace($GameDir)) {
        if (-not (Test-Path -LiteralPath $GameDir -PathType Container)) {
            throw "The specified game directory was not found: $GameDir"
        }
        $explicitLevel = Get-LevelPathFromGameDir -Directory (Resolve-Path -LiteralPath $GameDir).Path
        if (-not (Test-Path -LiteralPath $explicitLevel -PathType Leaf)) {
            throw "level0 was not found under the specified game directory: $explicitLevel"
        }
        return (Resolve-Path -LiteralPath $explicitLevel).Path
    }

    $candidates = New-Object 'System.Collections.Generic.List[string]'

    # Steam registers the game in the uninstall database with InstallLocation.
    $uninstallRoots = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    foreach ($registryRoot in $uninstallRoots) {
        try {
            $entries = Get-ItemProperty -Path $registryRoot -ErrorAction SilentlyContinue |
                Where-Object { $_.DisplayName -match '^Reanimation Inc\.?' }
            foreach ($entry in @($entries)) {
                if ($entry.InstallLocation) {
                    $candidate = Get-LevelPathFromGameDir -Directory $entry.InstallLocation
                    Add-UniqueCandidate -List $candidates -Path $candidate
                }
            }
        } catch {
            # The registry view may be unavailable on some systems.
        }
    }

    # Fall back to Steam's library configuration.
    foreach ($libraryRoot in (Get-SteamLibraryRoots)) {
        $candidate = Join-Path $libraryRoot 'steamapps\common\Reanimation Inc\Reanimation inc_Data\level0'
        Add-UniqueCandidate -List $candidates -Path $candidate
    }

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }

    throw @'
The game could not be located automatically.
Find this file first:
  <Steam library>\steamapps\common\Reanimation Inc\Reanimation inc_Data\level0
Then run the script again with -GameDir or -LevelFile.
Example:
  .\Reanimation-BleedButtonFix.ps1 -Action Apply -GameDir "D:\SteamLibrary\steamapps\common\Reanimation Inc"
'@
}

function Test-BytesAtPatchOffset {
    param(
        [Parameter(Mandatory)][byte[]]$FileBytes,
        [Parameter(Mandatory)][byte[]]$Expected
    )
    if ($FileBytes.Length -le $PatchOffset + 3) {
        return $false
    }
    for ($i = 0; $i -lt 4; $i++) {
        if ($FileBytes[$PatchOffset + $i] -ne $Expected[$i]) {
            return $false
        }
    }
    return $true
}

$fullPath = Resolve-LevelFile
$hash = Get-Sha256 -Path $fullPath
$bytes = [System.IO.File]::ReadAllBytes($fullPath)
$hasOriginalBytes = Test-BytesAtPatchOffset -FileBytes $bytes -Expected $OriginalBytes
$hasPatchedBytes = Test-BytesAtPatchOffset -FileBytes $bytes -Expected $PatchedBytes

$state = if ($hash -eq $OriginalHash -and $hasOriginalBytes) {
    'Original'
} elseif ($hash -eq $PatchedHash -and $hasPatchedBytes) {
    'Patched'
} else {
    'Unknown'
}

Write-Host "File: $fullPath"
Write-Host "SHA-256: $hash"
Write-Host "State: $state"

if ($Action -eq 'Status') {
    if ($state -eq 'Unknown') {
        Write-Warning 'This is not the known v1.0 file. No changes were made.'
        exit 2
    }
    exit 0
}

if ($state -eq 'Unknown') {
    throw 'The file hash or bytes at the patch offset do not match. Steam may have updated the game. No changes were made.'
}

if ($Action -eq 'Apply' -and $state -eq 'Patched') {
    Write-Host 'The fix is already installed; no write is needed.'
    exit 0
}

if ($Action -eq 'Restore' -and $state -eq 'Original') {
    Write-Host 'The file is already original; no restore is needed.'
    exit 0
}

$running = Get-Process -Name 'Reanimation inc' -ErrorAction SilentlyContinue
if ($running) {
    throw 'The game is still running. Exit the game completely, then run this script again.'
}

if ($Action -eq 'Apply') {
    $replacement = $PatchedBytes
    $expectedHash = $PatchedHash
} else {
    $replacement = $OriginalBytes
    $expectedHash = $OriginalHash
}

for ($i = 0; $i -lt 4; $i++) {
    $bytes[$PatchOffset + $i] = $replacement[$i]
}
[System.IO.File]::WriteAllBytes($fullPath, $bytes)

$newHash = Get-Sha256 -Path $fullPath
if ($newHash -ne $expectedHash) {
    throw "Post-write verification failed: $newHash"
}

if ($Action -eq 'Apply') {
    Write-Host 'Fix installed and verified with SHA-256.'
    Write-Host 'Start the game and click the blue bandage icon.'
} else {
    Write-Host 'Original file restored and verified with SHA-256.'
}
