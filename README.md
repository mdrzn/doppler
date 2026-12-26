# Doppler

Doppler is a Windows task manager that includes processes running in WSL 2. Search for `os:wsl mem>500mb` to see which Linux processes are using more than 500 MiB. Select a result to inspect its recent CPU and memory usage, follow its parent or find its children in the same distribution.

The Windows app and its Linux probe are written in [Blood](https://github.com/anomalyco/blood). Version 0.2.0 targets x64.

## Running the portable build

Extract the entire ZIP to a local Windows drive. Keep `Doppler.exe` and `doppler-probe` together. Open `Doppler.exe` as your regular user.

The Windows application targets x64 and was tested on Windows 11. It uses the Microsoft Visual C++ x64 runtime. The Linux probe in this build requires x86-64, glibc 2.34 or later and standard WSL drive mounts such as `/mnt/c`. Windows monitoring works independently of WSL.

For Linux processes, open the distribution you normally work in. Doppler asks WSL for running version 2 distributions and starts the probe as the default Linux user in each. It does not install a daemon. The distribution can stay active while polling. If you shut it down between the check and the probe launch, WSL may restart it. Switch off **Monitor WSL 2** in Settings before shutting down a distribution if that matters.

## Using the process list

Click a column heading to sort, then click it again to reverse the order. The sidebar filters by Windows, all WSL distributions or one distribution. The three buttons beside the search filters switch between the flat list, the process tree and applications.

* **Process tree** groups children under their parents within each environment. Expand or collapse a branch with the chevron. Searches temporarily flatten the tree.
* **Applications** totals CPU, memory and I/O by executable name within each environment. A `≥` before an I/O rate indicates a partial total. Hover the row to check coverage. Windows names ignore ASCII case. Linux names keep their case. Select an application to see its PIDs. Two executables with the same name can share a group even if they live in different folders. Group totals are for inspection only.
* **Process details** opens when you select a row. The panel follows the process when the list reorders. Click the PID or executable path to copy it. Right-click a row to see its actions. The pin keeps a shortcut in the sidebar for the current session while the process runs. Up to eight pins are kept, with space for more of them in taller windows.
* **View options** changes the row density, chart visibility and always-on-top setting. In a narrow window, some columns move into the details panel. Wide windows can display the list, application totals and performance graphs together.

**Coding agents** follows descendants of processes named `codex`, `claude`, `opencode`, `aider`, `gemini`, `copilot`, `cursor-agent` or `goose`, including Windows executables. It can miss tools launched under generic names such as `node`. On Linux the probe checks for a Git repository above the working directory. Only its final folder name appears in the results.

### Search

The filter button next to the search field inserts editable examples. You can combine filters with a process name, environment or Git folder. Plain numbers match part of a PID. Use `pid:` for an exact match.

| Query | Matches |
| --- | --- |
| `chrome mem>500mb cpu>1%` | Chrome processes above both thresholds |
| `os:windows io>=1mb` | Windows processes transferring at least 1 MiB/s |
| `os:wsl project:server` | Linux processes in a Git folder containing “server” |
| `pid:1234` | PID 1234 across the selected environments |
| `ppid:1234` | Processes that report 1234 as their parent PID |

Use `>`, `>=`, `<` or `<=` and a decimal point. CPU uses percentages. Memory and I/O accept KiB, MiB and GiB, with MiB as the default. The short forms KB, MB and GB also use powers of 1024. Keep each filter together without internal spaces. Missing I/O readings and unavailable memory values do not match thresholds.

### Keyboard

| Shortcut | Action |
| --- | --- |
| Ctrl+F or Ctrl+K | Focus search |
| Ctrl+L | Insert a search filter |
| Esc | Dismiss the current panel, return to applications or clear a filter |
| Up / Down, Home / End, PgUp / PgDn | Move the selection |
| Left / Right | Collapse or expand a branch, or change the performance graph |
| Enter | Open the highlighted application or activate a focused control |
| Ctrl+C / Ctrl+D | Copy the selected PID or toggle its pin outside search |
| Shift+F10 | Open the selected process menu |
| Tab / Shift+Tab | Move focus between controls |
| Ctrl+1 through Ctrl+5 | Change pages |
| F1 | Show keyboard shortcuts |
| Space | Pause or resume monitoring |
| F5 | Resume and request fresh samples |
| Delete | Ask for confirmation before ending the selected task |

Windows force-quits the chosen process. Linux sends SIGTERM, which a process can handle or ignore. Unsaved changes can be lost. Each action rechecks the process start time. Windows checks the logon session and rejects protected, critical or elevated targets. Linux requires a matching unprivileged user and uses a pidfd. A read-only row has no end button.

## Interpreting the numbers

* Windows memory per process is the working set. Linux reports resident memory from `/proc`. Shared pages can appear more than once. Windows physical memory already includes memory used by the WSL virtual machine. The blue row bars are relative to the largest memory value in the filtered list.
* CPU percentages use the capacity of the host or guest. Windows compares consecutive samples. The Linux probe measures a 150 ms interval and polls at most once every two seconds. Samples can arrive at different times.
* Each CPU sparkline uses its own vertical scale. Doppler retains up to 24 samples per accessible process for the first 8,192 tracked tasks in each environment. The selected process can accumulate up to 60 samples. The history is kept in memory and discarded when the app exits.
* **I/O** adds read and write transfer rates. Windows uses [process I/O counters](https://learn.microsoft.com/en-us/windows/win32/api/winnt/ns-winnt-io_counters). Linux uses [rchar and wchar](https://man7.org/linux/man-pages/man5/proc_pid_io.5.html), which can include counters from children that the parent has waited for. Transfers can include cache hits, pipes and other non-disk activity. **Disk** in Performance measures physical disks separately. Some WSL kernels omit `/proc/<pid>/io`. Doppler shows a dash for unavailable readings.
* **Performance** retains up to 60 readings per series. Choose 15, 30 or 60 samples, then hover to see a reading and its age relative to the newest sample. Points are spaced by sample number. WSL memory and guest CPU come from the first distribution with valid counters. The network chart sums Windows interfaces, including virtual ones. GPU shows the busiest engine.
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

The JSON contains `sources` and `performance`. Each source includes an `error` field so a missing helper or failed distribution can be diagnosed while other results remain available. Memory values are bytes. Row fields `io_read` and `io_write` are bytes per second, or `-1` when unavailable. Process start stamps are native identifiers. Preserve their integer precision. The snapshot can contain private process and project names.

## Optional Docker view

**Containers** queries the local Windows Docker named pipe through Docker Desktop's CLI. Set `DOPPLER_DOCKER_EXE` to an absolute path ending in `docker.exe` for a custom installation. Click a container to view recent logs, start it or stop it. Changes require confirmation. This version was tested with a substitute CLI and still needs verification with a running Docker engine.

## Build from source

Use Blood 0.0.24 with its native build tools on both Windows and WSL. Check out the repository on a local Windows drive. From PowerShell in the repository root, run

```powershell
.\tools\build.ps1 -Distribution Ubuntu
.\tests\smoke.ps1 -Distribution Ubuntu
```

Omit `-Distribution` to build with the default distribution. To use an existing Linux binary, pass `-ProbeFile path\to\doppler-probe` instead. On Linux, `bash tools/build-linux.sh` builds the probe separately. The finished files go in `dist`. Run `blood test` and `blood lint` from the repository root on each platform.

The `desktop` package draws a native Win32 window with GDI and GDI+. Windows sampling runs on a separate thread from WSL and Docker. Only the UI thread draws. Windows icons come from embedded resources on local fixed drives when available. The `host` package reads Windows counters and calls the WSL and Docker clients. The `probe` package reads Linux procfs. Both executables share the process schema in `model`.

### Measuring a build

From the repository root, run `.\tests\measure.ps1 -Folder .\dist` in a new PowerShell process. This opens a separate offscreen instance with a fresh settings path, a 1,800 × 1,150 pixel client area and the default two-second update interval. It samples the Windows GUI process for 60 seconds after a 12-second warmup. The figures exclude WSL and child processes. CPU utilization is relative to one logical processor.

Pass `-MessageBatches 60 -Warmup 8` to time 6,000 synchronous WM_NULL messages instead of the fixed duration run. This measures how quickly the UI thread services a message. The script reports its actual duration, including scheduler delays. Compare builds with the same active distributions and similar workloads.

## Removal and license

Close the application and delete its folder. To clear saved preferences, remove `%LOCALAPPDATA%\Doppler\settings.json`. Doppler does not create a service, startup entry or scheduled task.

[MIT](LICENSE) © 2026 mdrzn. See the [Blood license](BLOOD-LICENSE.txt) and [third-party notices](THIRD-PARTY-NOTICES.md) for bundled components.
