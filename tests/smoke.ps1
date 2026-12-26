# SPDX-License-Identifier: MIT
# Usage after building: .\tests\smoke.ps1 -Distribution Ubuntu
[CmdletBinding()]
param(
    [string] $Folder,
    [string] $Distribution
)
$ErrorActionPreference = 'Stop'
if (!$Folder) { $Folder = Join-Path (Split-Path -Parent $PSScriptRoot) "dist" }
$exe = Join-Path $Folder 'Doppler.exe'
if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Missing $exe" }
if (!(Test-Path -LiteralPath (Join-Path $Folder 'doppler-probe') -PathType Leaf)) {
    throw 'Missing doppler-probe'
}

$oldEncoding = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    $snapshot = & $exe --json | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) { throw "Snapshot exited with $LASTEXITCODE" }
} finally {
    [Console]::OutputEncoding = $oldEncoding
}
$win = $snapshot.sources[0]
if ($win.name -ne 'Windows' -or $win.error) { throw "Windows sample failed. $($win.error)" }
if (!($win.rows | Where-Object { $_.pid -eq $PID -and $_.stamp -gt 0 })) {
    throw "Doppler could not identify the calling PowerShell process ($PID)."
}
if ($Distribution) {
    $guest = @($snapshot.sources | Select-Object -Skip 1 | Where-Object { $_.name -eq $Distribution })
    if ($guest.Count -ne 1) { throw "Expected a running WSL 2 distribution named $Distribution." }
    if ($guest[0].error -or $guest[0].rows.Count -lt 1) {
        throw "$Distribution sample failed. $($guest[0].error)"
    }
}
foreach ($source in $snapshot.sources) {
    if ($source.error) { Write-Warning "$($source.name) $($source.error)"; continue }
    if ($source.available -gt $source.total -or $source.cpu -lt 0 -or $source.cpu -gt 100) {
        throw "Invalid resource counters in $($source.name)."
    }
    $ids = [Collections.Generic.HashSet[long]]::new()
    foreach ($row in $source.rows) {
        if ($row.pid -le 0 -or !$ids.Add($row.pid) -or $row.cpu -lt 0 -or $row.cpu -gt 100) {
            throw "Unexpected process record in $($source.name)."
        }
        if ($null -eq $row.io_read -or $null -eq $row.io_write -or
            (($row.io_read -lt 0 -or $row.io_write -lt 0) -and
             ($row.io_read -ne -1 -or $row.io_write -ne -1))) {
            throw "Unexpected I/O counters in $($source.name)."
        }
    }
    $readable = @($source.rows | Where-Object { $_.io_read -ge 0 -and $_.io_write -ge 0 }).Count
    Write-Output "$($source.name)  $($ids.Count) processes, $readable with I/O counters"
}
