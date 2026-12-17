# Steam-Tracked-Clementine - AddToSteam.ps1
# Registers the existing tracking launcher as a non-Steam game.
# Compatible with Windows PowerShell 5.1 (Windows 10/11).

$ErrorActionPreference = 'Stop'

function Read-NullTerminatedString {
    param([System.IO.BinaryReader]$Reader)
    $bytes = New-Object 'System.Collections.Generic.List[byte]'
    while ($true) {
        $b = $Reader.ReadByte()
        if ($b -eq 0) { break }
        $bytes.Add($b)
    }
    return [System.Text.Encoding]::UTF8.GetString($bytes.ToArray())
}

function Read-BinaryVdfObject {
    param([System.IO.BinaryReader]$Reader, [string]$ObjectName)
    $children = New-Object 'System.Collections.Generic.List[object]'
    while ($true) {
        $type = $Reader.ReadByte()
        if ($type -eq 8) { break }
        $name = Read-NullTerminatedString $Reader
        $node = [ordered]@{ Type = [int]$type; Name = $name; Value = $null; Children = $null }
        switch ($type) {
            0 { $node.Children = Read-BinaryVdfObject $Reader $name }
            1 { $node.Value = Read-NullTerminatedString $Reader }
            2 { $node.Value = $Reader.ReadInt32() }
            3 { $node.Value = $Reader.ReadSingle() }
            4 { $node.Value = $Reader.ReadUInt32() }
            5 {
                $wideBytes = New-Object 'System.Collections.Generic.List[byte]'
                while ($true) {
                    $lo = $Reader.ReadByte(); $hi = $Reader.ReadByte()
                    if ($lo -eq 0 -and $hi -eq 0) { break }
                    $wideBytes.Add($lo); $wideBytes.Add($hi)
                }
                $node.Value = [System.Text.Encoding]::Unicode.GetString($wideBytes.ToArray())
            }
            6 { $node.Value = $Reader.ReadBytes(4) }
            7 { $node.Value = $Reader.ReadUInt64() }
            default { throw "Unsupported binary VDF value type $type." }
        }
        $children.Add([pscustomobject]$node)
    }
    return ,$children
}

function Write-NullTerminatedString {
    param([System.IO.BinaryWriter]$Writer, [string]$Value)
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Value)
    $Writer.Write($bytes)
    $Writer.Write([byte]0)
}

function Write-BinaryVdfObject {
    param([System.IO.BinaryWriter]$Writer, $Children)
    foreach ($node in $Children) {
        $Writer.Write([byte]$node.Type)
        Write-NullTerminatedString $Writer $node.Name
        switch ([int]$node.Type) {
            0 { Write-BinaryVdfObject $Writer $node.Children }
            1 { Write-NullTerminatedString $Writer ([string]$node.Value) }
            2 { $Writer.Write([int]$node.Value) }
            3 { $Writer.Write([single]$node.Value) }
            4 { $Writer.Write([uint32]$node.Value) }
            5 {
                $bytes = [System.Text.Encoding]::Unicode.GetBytes([string]$node.Value)
                $Writer.Write($bytes); $Writer.Write([byte]0); $Writer.Write([byte]0)
            }
            6 { $Writer.Write([byte[]]$node.Value) }
            7 { $Writer.Write([uint64]$node.Value) }
            default { throw "Unsupported binary VDF value type $($node.Type)." }
        }
    }
    $Writer.Write([byte]8)
}

function Get-ChildNode {
    param($Children, [string]$Name)
    foreach ($node in $Children) {
        if ($node.Name -ceq $Name) { return $node }
    }
    return $null
}

function Set-StringNode {
    param($Children, [string]$Name, [string]$Value)
    $node = Get-ChildNode $Children $Name
    if ($null -eq $node) {
        $Children.Add([pscustomobject]@{ Type = 1; Name = $Name; Value = $Value; Children = $null })
    } else {
        $node.Type = 1; $node.Value = $Value; $node.Children = $null
    }
}

function Set-IntNode {
    param($Children, [string]$Name, [int]$Value)
    $node = Get-ChildNode $Children $Name
    if ($null -eq $node) {
        $Children.Add([pscustomobject]@{ Type = 2; Name = $Name; Value = $Value; Children = $null })
    } else {
        $node.Type = 2; $node.Value = $Value; $node.Children = $null
    }
}


try {
    $projectDir = $PSScriptRoot
    $launcher = Join-Path $projectDir 'SteamTrackedLauncher.bat'
    if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) {
        throw "SteamTrackedLauncher.bat was not found beside AddToSteam.ps1: $launcher"
    }
    $launcher = (Get-Item -LiteralPath $launcher).FullName

    $steamPath = $null
    $registryPaths = @(
        'HKCU:\Software\Valve\Steam',
        'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam',
        'HKLM:\SOFTWARE\Valve\Steam'
    )
    foreach ($registryPath in $registryPaths) {
        if (Test-Path $registryPath) {
            $key = Get-ItemProperty -LiteralPath $registryPath
            if ($key.SteamPath) { $steamPath = [Environment]::ExpandEnvironmentVariables($key.SteamPath); break }
            if ($key.InstallPath) { $steamPath = [Environment]::ExpandEnvironmentVariables($key.InstallPath); break }
        }
    }
    if (-not $steamPath -or -not (Test-Path -LiteralPath $steamPath -PathType Container)) {
        throw 'Could not locate the Steam installation through the Windows registry.'
    }
    $steamPath = (Get-Item -LiteralPath $steamPath).FullName

    if (Get-Process -Name steam -ErrorAction SilentlyContinue) {
        throw 'Steam is running. Exit Steam completely (including the system-tray icon), then run Setup.bat again.'
    }

    $userdata = Join-Path $steamPath 'userdata'
    if (-not (Test-Path -LiteralPath $userdata -PathType Container)) {
        throw "Steam userdata folder was not found: $userdata"
    }
    $profiles = @(Get-ChildItem -LiteralPath $userdata -Directory | Where-Object { $_.Name -match '^\d+$' })
    if ($profiles.Count -eq 0) { throw 'No Steam user profile was found under Steam\userdata.' }

    $profileCandidates = @()
    foreach ($profile in $profiles) {
        $configDir = Join-Path $profile.FullName 'config'
        $vdfPath = Join-Path $configDir 'shortcuts.vdf'
        if (Test-Path -LiteralPath $vdfPath -PathType Leaf) {
            $profileCandidates += [pscustomobject]@{ Profile = $profile; ConfigDir = $configDir; VdfPath = $vdfPath }
        }
    }
    if ($profileCandidates.Count -gt 1) {
        throw 'Multiple Steam profiles contain shortcuts.vdf. To avoid modifying the wrong account, this installer requires selecting the intended Steam profile first.'
    }
    if ($profileCandidates.Count -eq 1) {
        $chosen = $profileCandidates[0]
    } elseif ($profiles.Count -eq 1) {
        $configDir = Join-Path $profiles[0].FullName 'config'
        $chosen = [pscustomobject]@{ Profile = $profiles[0]; ConfigDir = $configDir; VdfPath = (Join-Path $configDir 'shortcuts.vdf') }
    } else {
        throw 'Multiple Steam profiles were found and none has an existing shortcuts.vdf. Cannot safely determine the intended account.'
    }

    if (-not (Test-Path -LiteralPath $chosen.ConfigDir -PathType Container)) {
        New-Item -ItemType Directory -Path $chosen.ConfigDir -Force | Out-Null
    }

    $gameName = 'Phantasy Star Universe Clementine'
    $target = Join-Path $env:WINDIR 'System32\cmd.exe'
    $startIn = Join-Path $env:WINDIR 'System32'
    $launchOptions = '/c call "' + $launcher + '"'
    # Steam stores exe and StartDir with surrounding quotes in the VDF string.
    $exeValue = '"' + $target + '"'
    $startDirValue = '"' + $startIn + '"'

    $rootChildren = New-Object 'System.Collections.Generic.List[object]'
    if (Test-Path -LiteralPath $chosen.VdfPath -PathType Leaf) {
        $stream = [System.IO.File]::OpenRead($chosen.VdfPath)
        try {
            $reader = New-Object System.IO.BinaryReader($stream)
            $rootType = $reader.ReadByte()
            if ($rootType -ne 0) { throw 'shortcuts.vdf has an unexpected root format.' }
            $rootName = Read-NullTerminatedString $reader
            if ($rootName -cne 'shortcuts') { throw 'shortcuts.vdf does not contain the expected shortcuts root.' }
            $rootChildren = Read-BinaryVdfObject $reader 'shortcuts'

            # Steam may append one additional 0x08 end marker after the root
            # object's terminator. Accept only that exact known variation and
            # preserve it when writing the file back. Any other trailing bytes
            # remain a hard error to protect the user's existing shortcuts.
            $trailingBytes = [byte[]]@()
            $remaining = [int]($stream.Length - $stream.Position)
            if ($remaining -gt 0) {
                if ($remaining -ne 1) {
                    throw "shortcuts.vdf contains $remaining unexpected trailing bytes; refusing to rewrite it."
                }
                $trailingBytes = $reader.ReadBytes(1)
                if ($trailingBytes.Length -ne 1 -or $trailingBytes[0] -ne 8) {
                    throw 'shortcuts.vdf contains an unrecognized trailing byte; refusing to rewrite it.'
                }
            }
        } finally {
            if ($reader) { $reader.Dispose() } else { $stream.Dispose() }
        }
    }

    # Find an existing Clementine entry by name, otherwise append a new numbered object.
    $existing = $null
    foreach ($entry in $rootChildren) {
        if ($entry.Type -eq 0) {
            $entryName = Get-ChildNode $entry.Children 'appname'
            if ($entryName -and $entryName.Value -ceq $gameName) { $existing = $entry; break }
        }
    }

    if ($null -eq $existing) {
        $numericNames = @($rootChildren | Where-Object { $_.Name -match '^\d+$' } | ForEach-Object { [int]$_.Name })
        $nextIndex = 0
        if ($numericNames.Count -gt 0) { $nextIndex = (($numericNames | Measure-Object -Maximum).Maximum) + 1 }
        $entryChildren = New-Object 'System.Collections.Generic.List[object]'
        $existing = [pscustomobject]@{ Type = 0; Name = [string]$nextIndex; Value = $null; Children = $entryChildren }
        $rootChildren.Add($existing)
    }

    Set-StringNode $existing.Children 'appname' $gameName
    Set-StringNode $existing.Children 'exe' $exeValue
    Set-StringNode $existing.Children 'StartDir' $startDirValue
    Set-StringNode $existing.Children 'icon' ''
    Set-StringNode $existing.Children 'ShortcutPath' ''
    Set-StringNode $existing.Children 'LaunchOptions' $launchOptions
    Set-IntNode $existing.Children 'IsHidden' 0
    Set-IntNode $existing.Children 'AllowDesktopConfig' 1
    Set-IntNode $existing.Children 'AllowOverlay' 1
    Set-IntNode $existing.Children 'OpenVR' 0
    Set-IntNode $existing.Children 'Devkit' 0
    Set-StringNode $existing.Children 'DevkitGameID' ''
    Set-IntNode $existing.Children 'LastPlayTime' 0
    Set-StringNode $existing.Children 'FlatpakAppID' ''
    Set-StringNode $existing.Children 'sortas' $gameName
    $tags = Get-ChildNode $existing.Children 'tags'
    if ($null -eq $tags) {
        $tagsChildren = New-Object 'System.Collections.Generic.List[object]'
        $existing.Children.Add([pscustomobject]@{ Type = 0; Name = 'tags'; Value = $null; Children = $tagsChildren })
    } elseif ($tags.Type -ne 0) {
        $tags.Type = 0; $tags.Value = $null; $tags.Children = New-Object 'System.Collections.Generic.List[object]'
    }

    # Record the original state so a failed write/verification can be rolled back.
    $originalVdfExisted = Test-Path -LiteralPath $chosen.VdfPath -PathType Leaf
    $backupPath = $null
    $writeAttempted = $false
    $tempPath = $chosen.VdfPath + '.tmp'

    # Back up the original before writing. Millisecond timestamps plus a
    # collision check ensure an existing backup is never overwritten.
    if ($originalVdfExisted) {
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
        $backupPath = $chosen.VdfPath + '.backup-' + $stamp
        $suffix = 1
        while (Test-Path -LiteralPath $backupPath) {
            $backupPath = $chosen.VdfPath + '.backup-' + $stamp + '-' + $suffix
            $suffix++
        }
        Copy-Item -LiteralPath $chosen.VdfPath -Destination $backupPath -ErrorAction Stop
        Write-Host "Backup: $backupPath"
    }

    try {
        $outStream = [System.IO.File]::Open($tempPath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
        try {
            $writer = New-Object System.IO.BinaryWriter($outStream)
            $writer.Write([byte]0)
            Write-NullTerminatedString $writer 'shortcuts'
            Write-BinaryVdfObject $writer $rootChildren
            # Preserve the optional Steam trailing terminator found in the source.
            if ($trailingBytes -and $trailingBytes.Length -gt 0) {
                $writer.Write([byte[]]$trailingBytes)
            }
            $writer.Flush()
        } finally {
            if ($writer) { $writer.Dispose() } else { $outStream.Dispose() }
        }

        $writeAttempted = $true
        Move-Item -LiteralPath $tempPath -Destination $chosen.VdfPath -Force

        # Read back the saved file and verify the Clementine entry and key fields.
        $verifyStream = [System.IO.File]::OpenRead($chosen.VdfPath)
        try {
            $verifyReader = New-Object System.IO.BinaryReader($verifyStream)
            if ($verifyReader.ReadByte() -ne 0 -or (Read-NullTerminatedString $verifyReader) -cne 'shortcuts') {
                throw 'Verification failed: saved shortcuts.vdf root is invalid.'
            }
            $verifiedChildren = Read-BinaryVdfObject $verifyReader 'shortcuts'
            $verifyRemaining = [int]($verifyStream.Length - $verifyStream.Position)
            if ($verifyRemaining -gt 0) {
                if ($verifyRemaining -ne 1) {
                    throw 'Verification failed: saved shortcuts.vdf has unexpected trailing data.'
                }
                $verifyTail = $verifyReader.ReadBytes(1)
                if ($verifyTail.Length -ne 1 -or $verifyTail[0] -ne 8) {
                    throw 'Verification failed: saved shortcuts.vdf has an invalid trailing marker.'
                }
            }
        } finally {
            if ($verifyReader) { $verifyReader.Dispose() } else { $verifyStream.Dispose() }
        }
        $verified = $false
        foreach ($entry in $verifiedChildren) {
            if ($entry.Type -eq 0) {
                $nameNode = Get-ChildNode $entry.Children 'appname'
                $exeNode = Get-ChildNode $entry.Children 'exe'
                $dirNode = Get-ChildNode $entry.Children 'StartDir'
                $optionsNode = Get-ChildNode $entry.Children 'LaunchOptions'
                if ($nameNode -and $nameNode.Value -ceq $gameName -and
                    $exeNode -and $exeNode.Value -ceq $exeValue -and
                    $dirNode -and $dirNode.Value -ceq $startDirValue -and
                    $optionsNode -and $optionsNode.Value -ceq $launchOptions) { $verified = $true; break }
            }
        }
        if (-not $verified) { throw 'Steam shortcut was written, but verification did not find the expected Clementine entry.' }
    } catch {
        $writeError = $_
        if ($writeAttempted) {
            try {
                if ($backupPath -and (Test-Path -LiteralPath $backupPath -PathType Leaf)) {
                    $restoreTempPath = $chosen.VdfPath + '.restore.tmp'
                    Copy-Item -LiteralPath $backupPath -Destination $restoreTempPath -ErrorAction Stop
                    Move-Item -LiteralPath $restoreTempPath -Destination $chosen.VdfPath -Force -ErrorAction Stop
                    Write-Host 'The original shortcuts.vdf was restored from its backup.' -ForegroundColor Yellow
                } elseif (-not $originalVdfExisted -and (Test-Path -LiteralPath $chosen.VdfPath -PathType Leaf)) {
                    Remove-Item -LiteralPath $chosen.VdfPath -Force -ErrorAction Stop
                    Write-Host 'The incomplete shortcuts.vdf created by this run was removed.' -ForegroundColor Yellow
                }
            } catch {
                throw "Write/verification failed: $($writeError.Exception.Message) Rollback also failed: $($_.Exception.Message) Backup: $backupPath"
            }
        }
        throw $writeError
    } finally {
        if (Test-Path -LiteralPath $tempPath -PathType Leaf) {
            Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
        }
    }

    Write-Host 'Steam shortcut registered and verified successfully.'
    Write-Host "Steam profile: $($chosen.Profile.Name)"
    Write-Host "Steam shortcuts: $($chosen.VdfPath)"
    Write-Host "Target: $target"
    Write-Host "Start In: $startIn"
    Write-Host "Launch Options: $launchOptions"
    exit 0
}
catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}