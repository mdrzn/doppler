# SPDX-License-Identifier: MIT
# Usage after building: .\tests\smoke.ps1 -Distribution Ubuntu -ExpectedVersion 0.3.1
[CmdletBinding()]
param(
    [string] $Folder,
    [string] $Distribution,
    [ValidateNotNullOrEmpty()][string] $ExpectedVersion
)
$ErrorActionPreference = 'Stop'
if (!$Folder) { $Folder = Join-Path (Split-Path -Parent $PSScriptRoot) "dist" }
$exe = Join-Path $Folder 'Doppler.exe'
if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Missing $exe" }
if (!(Test-Path -LiteralPath (Join-Path $Folder 'doppler-probe') -PathType Leaf)) {
    throw 'Missing doppler-probe'
}

$oldEncoding = [Console]::OutputEncoding
$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
try {
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    if ($ExpectedVersion) {
        # A pipeline waits for stdout from the GUI subsystem application.
        $version = & $exe --version | Out-String
        if ($LASTEXITCODE -ne 0 -or $version.Trim() -cne "Doppler $ExpectedVersion") {
            throw "Expected Doppler $ExpectedVersion. Received '$($version.Trim())'."
        }
    }
    # Let Windows choose a free local port. No client connection is needed.
    $listener.Start(1)
    $port = $listener.LocalEndpoint.Port
    $snapshot = & $exe --json | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) { throw "Snapshot exited with $LASTEXITCODE" }
    $filtered = & $exe --json --windows-only --query "pid:$PID port:$port" | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0 -or $filtered.sources.Count -ne 1 -or
        $filtered.sources[0].rows.Count -ne 1 -or $filtered.sources[0].rows[0].pid -ne $PID) {
        throw 'A scoped Windows snapshot did not identify the test listener.'
    }
    if ($null -eq $snapshot.sessions -or $null -eq $snapshot.projects) {
        throw 'Snapshot is missing group summaries.'
    }
    $null = & $exe --json --query 'port:65536' | Out-String
    if ($LASTEXITCODE -eq 0) { throw 'Invalid port search unexpectedly succeeded.' }
} finally {
    $listener.Stop()
    [Console]::OutputEncoding = $oldEncoding
}
$win = $snapshot.sources[0]
if ($win.name -ne 'Windows' -or $win.error) { throw "Windows sample failed. $($win.error)" }
$caller = @($win.rows | Where-Object { $_.pid -eq $PID -and $_.stamp -gt 0 })
if ($caller.Count -ne 1) {
    throw "Doppler could not identify the calling PowerShell process ($PID)."
}
$owned = @($caller[0].listeners | Where-Object {
    $_.port -eq $port -and $_.address -eq '127.0.0.1' -and !$_.v6
})
if (!$win.tcp_ok -or $owned.Count -ne 1) {
    throw "Doppler did not attribute the test loopback listener to PowerShell ($PID)."
}
Write-Output 'Windows TCP listener ownership verified.'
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
        if ($null -eq $row.gpu -or $null -eq $row.vram -or $null -eq $row.listeners -or
            ($row.gpu -ne -1 -and ($row.gpu -lt 0 -or $row.gpu -gt 100)) -or $row.vram -lt -1) {
            throw "Unexpected GPU or TCP data in $($source.name)."
        }
        foreach ($endpoint in $row.listeners) {
            if ($endpoint.port -lt 1 -or $endpoint.port -gt 65535 -or !$endpoint.address) {
                throw "Invalid listener in $($source.name)."
            }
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
