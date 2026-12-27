# SPDX-License-Identifier: MIT
# Given identical dist files and the same .NET compressor, repeated runs
# produce byte-for-byte identical ZIPs, independent of file timestamps.
[CmdletBinding()]
param(
    [ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+$')]
    [string] $Version = '0.3.1',
    [string] $Folder = (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist')
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression

$dist = Get-Item -LiteralPath $Folder -Force
if (!$dist.PSIsContainer -or ($dist.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Packaging requires a regular dist directory.'
}
$files = @(
    'BLOOD-LICENSE.txt', 'Doppler.exe', 'LICENSE', 'README.md',
    'THIRD-PARTY-NOTICES.md', 'UNICODE-LICENSE.txt', 'doppler-probe'
)
$name = "Doppler-$Version-windows-x64.zip"
$outputs = @($name, "$name.sha256")
foreach ($leaf in $files + $outputs) {
    $path = Join-Path $dist.FullName $leaf
    if (($leaf -in $outputs) -and !(Test-Path -LiteralPath $path)) { continue }
    $item = Get-Item -LiteralPath $path -Force
    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected a regular file at $path"
    }
}

# Build both outputs in a fresh staging directory. Never include a user's
# preferences, previous archives or other files left next to the executable.
$stage = Join-Path $dist.FullName ('.pack-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($stage)
try {
    $zip = Join-Path $stage $name
    $stream = [IO.File]::Open($zip, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
    try {
        $mode = [IO.Compression.ZipArchiveMode]::Create
        $archive = [IO.Compression.ZipArchive]::new($stream, $mode, $true)
        try {
            $stamp = [DateTimeOffset]::new(2000, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
            foreach ($leaf in $files) {
                $entry = $archive.CreateEntry($leaf, [IO.Compression.CompressionLevel]::Optimal)
                $entry.LastWriteTime = $stamp
                $entry.ExternalAttributes = 0
                $src = [IO.File]::OpenRead((Join-Path $dist.FullName $leaf))
                try {
                    $dst = $entry.Open()
                    try { $src.CopyTo($dst) } finally { $dst.Dispose() }
                } finally { $src.Dispose() }
            }
        } finally { $archive.Dispose() }
    } finally { $stream.Dispose() }

    $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
    [IO.File]::WriteAllText("$zip.sha256", "$hash  $name`n", [Text.Encoding]::ASCII)
    foreach ($leaf in $outputs) {
        $src = Join-Path $stage $leaf
        $dst = Join-Path $dist.FullName $leaf
        if ([IO.File]::Exists($dst)) {
            [IO.File]::Replace($src, $dst, (Join-Path $stage "$leaf.old"))
        } else {
            [IO.File]::Move($src, $dst)
        }
    }
    Write-Output "$hash  $name"
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force
}
