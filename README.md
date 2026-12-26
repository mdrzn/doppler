# Doppler

Doppler shows Windows and WSL 2 processes in one sortable list. When a build eats your RAM, you can see which Linux process is responsible, which distribution it runs in and which process launched it. The Windows application and its Linux probe are written in [Blood](https://github.com/anomalyco/blood).

## Running the portable build

Extract the entire ZIP to a local Windows drive. Keep `Doppler.exe` and `doppler-probe` together. Open `Doppler.exe` as your regular user.

The Windows application targets x64 and was tested on Windows 11. It uses the Microsoft Visual C++ x64 runtime. The Linux probe in this build requires x86-64, glibc 2.34 or later and standard WSL drive mounts such as `/mnt/c`. Windows monitoring works independently of WSL.

For Linux processes, open the distribution you normally work in. Doppler asks WSL for running version 2 distributions and starts the probe as the default Linux user in each. It does not install a daemon. The distribution can stay active while polling. If you shut it down between the check and the probe launch, WSL may restart it. Switch off **Monitor WSL 2** in Settings before shutting down a distribution if that matters.

## Using the process list

Click **Memory** or **CPU** to sort across environments. Click a distribution in the sidebar to focus on it. Search accepts a name, PID, environment or Git folder name. **Tree view** groups children under their parents within each environment. Searches temporarily flatten the tree.

**Coding agents** follows descendants of processes named `codex`, `claude`, `opencode`, `aider`, `gemini`, `copilot`, `cursor-agent` or `goose`, including Windows executables. It can miss tools launched under generic names such as `node`. On Linux the probe checks for a Git repository above the working directory. Only its final folder name appears in the results.

| Shortcut | Action |
| --- | --- |
| Ctrl+F | Focus search |
| Enter / Esc | Leave search / clear the filter |
| Up / Down, Home / End, PgUp / PgDn | Move the selection |
| Space | Pause or resume monitoring |
| F5 | Resume and request fresh samples |
| Delete | Ask for confirmation before ending the selected task |

Windows force-quits the chosen process. Linux sends SIGTERM, which a process can handle or ignore. Unsaved changes can be lost. Each action rechecks the process start time. Windows checks the logon session and rejects protected, critical or elevated targets. Linux requires a matching unprivileged user and uses a pidfd. A read-only row has no end button.

## Interpreting the numbers

* Windows memory per process is the working set. Linux reports resident memory from `/proc`. Shared pages can appear more than once. Windows physical memory already includes memory used by the WSL virtual machine.
* CPU percentages use the capacity of the host or guest. Windows compares consecutive samples. The Linux probe measures a 150 ms interval and polls at most once every two seconds. Samples can arrive at different times.
* **Performance** retains up to 60 samples. WSL memory and guest CPU come from the first distribution with valid counters. The network chart sums Windows interfaces, including virtual ones. GPU shows the busiest engine. Missing counters or inaccessible values may appear as a dash.
* **Settings** controls refresh speed, always-on-top, minimize-to-tray, WSL sampling and a memory warning at 90%. The warning resets below 85%.

## PowerShell

The command below collects a fresh snapshot independently of the desktop window and its settings. Pipe the output because the Windows build uses the GUI subsystem.

```powershell
$snapshot = .\Doppler.exe --json | ConvertFrom-Json
$snapshot.sources | ForEach-Object {
    $environment = $_.name
    if ($_.error) { Write-Warning $_.error }
    $_.rows | Select-Object @{n='Environment';e={$environment}}, name, pid, cpu, memory, project
} | Sort-Object memory -Descending | Select-Object -First 15
```

The JSON contains `sources` and `performance`. Each source includes an `error` field so a missing helper or failed distribution can be diagnosed while other results remain available. Memory values are bytes and transfer rates are bytes per second. Process start stamps are native identifiers. Preserve their integer precision. The snapshot can contain private process and project names.

## Optional Docker view

**Containers** queries the local Windows Docker named pipe through Docker Desktop's CLI. Set `DOPPLER_DOCKER_EXE` to an absolute path ending in `docker.exe` for a custom installation. Click a container to view recent logs, start it or stop it. Changes require confirmation. This version was tested with a substitute CLI and still needs verification with a running Docker engine.

## Build from source

Use Blood 0.0.24 with its native build tools on both Windows and WSL. Check out the repository on a local Windows drive. From PowerShell in the repository root, run

```powershell
.\tools\build.ps1 -Distribution Ubuntu
.\tests\smoke.ps1 -Distribution Ubuntu
```

Omit `-Distribution` to build with the default distribution. To use an existing Linux binary, pass `-ProbeFile path\to\doppler-probe` instead. On Linux, `bash tools/build-linux.sh` builds the probe separately. The finished files go in `dist`. Run `blood test` and `blood lint` from the repository root on each platform.

The `desktop` package uses Win32 and GDI. The `host` package samples Windows counters and runs the WSL and Docker clients on a worker thread. The `probe` package reads Linux procfs. Both executables share the process schema in `model`.

## Removal and license

Close the application and delete its folder. To clear saved preferences, remove `%LOCALAPPDATA%\Doppler\settings.json`. Doppler does not create a service, startup entry or scheduled task.

[MIT](LICENSE) © 2026 mdrzn. See the [Blood license](BLOOD-LICENSE.txt) and [third-party notices](THIRD-PARTY-NOTICES.md) for bundled components.
