# SPDX-License-Identifier: MIT
# Run from any directory. Requires Blood on Windows and either a WSL
# installation of Blood or a Linux x64 helper supplied with -ProbeFile.
[CmdletBinding(DefaultParameterSetName = 'WSL')]
param(
    [Parameter(ParameterSetName = 'WSL')]
    [ValidateNotNullOrEmpty()][string] $Distribution,
    [Parameter(ParameterSetName = 'File', Mandatory = $true)]
    [ValidateNotNullOrEmpty()][string] $ProbeFile
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$blood = (Get-Command blood.exe -CommandType Application -ErrorAction Stop).Source
if ($ProbeFile) {
    $probe = Get-Item -LiteralPath $ProbeFile -ErrorAction Stop
    if ($probe.PSIsContainer) { throw 'Expected a file for -ProbeFile.' }
}

function Assert-DopplerProbe([string] $Path) {
    # Never run a supplied helper during packaging. Check ELF64, little
    # endian, executable or PIE, and EM_X86_64 before publishing it.
    $stream = [IO.File]::OpenRead($Path)
    try {
        $header = New-Object byte[] 20
        if (($stream.Read($header, 0, 20) -ne 20) -or
            ([BitConverter]::ToString($header, 0, 7) -ne '7F-45-4C-46-02-01-01') -or
            ([BitConverter]::ToUInt16($header, 16) -notin @(2, 3)) -or
            ([BitConverter]::ToUInt16($header, 18) -ne 62)) {
            throw 'Expected an x86-64 Linux ELF binary for doppler-probe.'
        }
    } finally { $stream.Dispose() }
}

$out = Join-Path $root 'dist'
[void][IO.Directory]::CreateDirectory($out)
if ((Get-Item -LiteralPath $out -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'dist must be a regular directory.'
}
$leaf = '.doppler-' + [guid]::NewGuid().ToString('N')
$stage = Join-Path $out $leaf
[void][IO.Directory]::CreateDirectory($stage)
$oldCpu = $env:BLOOD_CPU
Push-Location -LiteralPath $root
try {
    $helper = Join-Path $stage 'doppler-probe'
    if ($ProbeFile) {
        [IO.File]::Copy($probe.FullName, $helper)
    } else {
        $wsl = Join-Path $env:SystemRoot 'System32\wsl.exe'
        $options = @()
        if ($Distribution) { $options = @('--distribution', $Distribution) }
        & $wsl @options --cd $root --exec bash tools/build-linux.sh "dist/$leaf/doppler-probe"
        if ($LASTEXITCODE -ne 0) { throw 'WSL build failed. Check Blood in WSL or supply -ProbeFile.' }
    }
    Assert-DopplerProbe $helper

    $env:BLOOD_CPU = 'x86-64'
    & $blood build --release desktop.main -o "dist/$leaf/Doppler.exe"
    if ($LASTEXITCODE -ne 0) { throw 'Windows build failed.' }

    foreach ($doc in @('LICENSE', 'README.md', 'BLOOD-LICENSE.txt', 'THIRD-PARTY-NOTICES.md', 'UNICODE-LICENSE.txt')) {
        if (Test-Path -LiteralPath $doc -PathType Leaf) {
            if ($doc -eq 'README.md') {
                # Keep the offline manual complete without broken links to
                # screenshots that only ship in the source repository.
                $text = [IO.File]::ReadAllText((Join-Path $root $doc))
                $text = $text -replace '(?m)^(!\[.*?\]\(docs/[^)]+\.png\)|\*The screenshots use .*?\*)\r?\n(\r?\n)?', ''
                [IO.File]::WriteAllText((Join-Path $stage $doc), $text, [Text.UTF8Encoding]::new($false))
            } else {
                Copy-Item -LiteralPath $doc -Destination $stage
            }
        }
    }

    # Publish only known outputs, leaving unrelated files in dist alone.
    $names = @('Doppler.exe', 'doppler-probe', 'LICENSE', 'README.md', 'BLOOD-LICENSE.txt', 'THIRD-PARTY-NOTICES.md', 'UNICODE-LICENSE.txt')
    foreach ($name in $names) {
        $dest = Join-Path $out $name
        if (Test-Path -LiteralPath $dest) {
            $item = Get-Item -LiteralPath $dest -Force
            if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                throw "Refusing to overwrite a directory or link at $dest"
            }
        }
    }
    foreach ($name in $names) {
        $src = Join-Path $stage $name
        if (![IO.File]::Exists($src)) { continue }
        $dest = Join-Path $out $name
        if ([IO.File]::Exists($dest)) {
            [IO.File]::Replace($src, $dest, (Join-Path $stage "$name.old"))
        } else {
            [IO.File]::Move($src, $dest)
        }
    }
    Write-Output "Built Doppler.exe and doppler-probe in $out"
} finally {
    $env:BLOOD_CPU = $oldCpu
    Pop-Location
    Remove-Item -LiteralPath $stage -Recurse -Force
}
