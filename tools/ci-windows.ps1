# SPDX-License-Identifier: MIT
# Run in a clean x64 Windows checkout. No WSL installation is needed.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string] $ProbeFile,
    [ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+$')]
    [string] $Version = '0.3.0',
    [string] $Archive
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$probe = (Get-Item -LiteralPath $ProbeFile).FullName
$base = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$tmp = Join-Path $base ('doppler-ci-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($tmp)
$old = @{}
foreach ($key in 'PATH', 'BLOOD_CACHE_DIR', 'BLOOD_CC', 'BLOOD_CPU', 'BLOOD_OFFLINE') {
    $old[$key] = [Environment]::GetEnvironmentVariable($key)
}
Push-Location -LiteralPath $root
try {
    if (!$Archive) {
        $Archive = Join-Path $tmp 'blood.zip'
        $url = 'https://github.com/anomalyco/blood/releases/download/v0.0.24/blood-0.0.24-windows-x86_64.zip'
        & curl.exe --fail --silent --show-error --location --retry 3 --proto '=https' --output $Archive $url
        if ($LASTEXITCODE -ne 0) { throw 'Blood download failed.' }
    }
    $expected = '4ccd1918b849cb54553112a2b00e8241a4e9b2b5f195dd6adef20937a86e1ab2'
    if ((Get-FileHash -LiteralPath $Archive -Algorithm SHA256).Hash -ne $expected) {
        throw 'Blood archive checksum mismatch.'
    }
    $toolchain = Join-Path $tmp 'toolchain'
    [void][IO.Directory]::CreateDirectory($toolchain)
    & tar.exe -xf $Archive -C $toolchain
    if ($LASTEXITCODE -ne 0) { throw 'Blood extraction failed.' }

    $clang = Join-Path $env:ProgramFiles 'LLVM\bin\clang.exe'
    if (!(Test-Path -LiteralPath $clang -PathType Leaf)) {
        $clang = (Get-Command clang.exe -CommandType Application).Source
    }
    $env:PATH = "$toolchain\bin;$(Split-Path -Parent $clang);$env:PATH"
    $env:BLOOD_CACHE_DIR = Join-Path $tmp 'cache'
    $env:BLOOD_CC = $clang
    $env:BLOOD_CPU = 'x86-64'
    $env:BLOOD_OFFLINE = '1'
    & blood.exe --version
    if ($LASTEXITCODE -ne 0) { throw 'Blood failed to start.' }
    foreach ($pkg in 'model', 'host', 'desktop') {
        foreach ($action in 'check', 'lint', 'test') {
            & blood.exe $action $pkg
            if ($LASTEXITCODE -ne 0) { throw "blood $action $pkg failed." }
        }
    }

    & "$PSScriptRoot\build.ps1" -ProbeFile $probe
    & "$PSScriptRoot\pack.ps1" -Version $Version
    $leaf = "Doppler-$Version-windows-x64.zip"
    $zip = Join-Path $root "dist\$leaf"
    $first = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
    & "$PSScriptRoot\pack.ps1" -Version $Version
    $second = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
    if ($first -ne $second -or [IO.File]::ReadAllText("$zip.sha256").Trim() -ne "$second  $leaf") {
        throw 'The packaged ZIP or SHA-256 sidecar is inconsistent.'
    }
    $release = Join-Path $tmp 'release'
    Expand-Archive -LiteralPath $zip -DestinationPath $release
    & "$root\tests\smoke.ps1" -Folder $release -ExpectedVersion $Version
    & "$root\tests\file-users.ps1" -Folder $release
} finally {
    Pop-Location
    foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key, $old[$key]) }
    Remove-Item -LiteralPath $tmp -Recurse -Force
}
