# SPDX-License-Identifier: MIT
# Exercise the packaged CLI against a disposable file under a local TEMP.
[CmdletBinding()]
param([string] $Folder)
$ErrorActionPreference = 'Stop'
if (!$Folder) { $Folder = Join-Path (Split-Path -Parent $PSScriptRoot) 'dist' }
$exe = Join-Path $Folder 'Doppler.exe'
$root = Join-Path ([IO.Path]::GetTempPath()) ('Doppler-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
$path = Join-Path $root ('test ' + [char]0xe8 + ' & owner.txt')
$oldEncoding = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    $birth = (Get-Process -Id $PID).StartTime.ToUniversalTime().ToFileTimeUtc()
    $file = [IO.File]::Open($path, [IO.FileMode]::CreateNew, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try {
        $held = & $exe --file-users $path | ConvertFrom-Json
        $matchesSelf = @($held.users | Where-Object {
            $_.pid -eq $PID -and $_.stamp -eq $birth -and $_.live -and $_.name
        })
        if ($LASTEXITCODE -ne 0 -or $held.error -or $matchesSelf.Count -ne 1) {
            throw "Could not match the test process and creation time. $($held.error)"
        }
    } finally { $file.Dispose() }
    $missing = & $exe --file-users ($path + '.missing') | ConvertFrom-Json
    if ($LASTEXITCODE -eq 0 -or !$missing.error -or $missing.users.Count -ne 0) {
        throw 'A missing file must return an explicit error.'
    }
    # Finish on a successful native command. The GitHub pwsh runner propagates
    # the last exit code, including the expected failure for a missing file.
    $after = & $exe --file-users $path | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0 -or $after.error -or $after.users.pid -contains $PID) {
        throw 'Stale holder after closing the temporary file.'
    }
    Write-Output 'Verified exclusive file owner, release and missing file.'
} finally {
    [Console]::OutputEncoding = $oldEncoding
    if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) }
    [IO.Directory]::Delete($root)
}
