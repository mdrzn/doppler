# <a href="https://github.com/mdrzn/doppler/releases"><img align="right" height="20" src="https://img.shields.io/github/downloads/mdrzn/doppler/total?color=2ea44f" alt="Release downloads"></a> <a href="README.it.md" title="Italiano"><img align="right" width="22" height="22" src="https://github.githubassets.com/images/icons/emoji/unicode/1f1ee-1f1f9.png?v8" alt="IT"></a><a href="README.md" title="English"><img align="right" width="22" height="22" src="https://github.githubassets.com/images/icons/emoji/unicode/1f1ec-1f1e7.png?v8" alt="EN"></a>&nbsp; Doppler

Doppler is a task manager for Windows and WSL 2. When a dev server says port 3000 is busy, you can follow the port to its process, see where it runs and open the coding session that started it.

The native Windows interface and Linux probe are written in [Blood](https://github.com/anomalyco/blood).

**[Download for Windows x64](https://github.com/mdrzn/doppler/releases/download/v0.3.1/Doppler-0.3.1-windows-x64.zip)** · [Release notes and files](https://github.com/mdrzn/doppler/releases/tag/v0.3.1)

![A Windows process and eight WSL agent trees ranked by memory, with their listening ports](docs/agents.png)

*The screenshots use fictional process data in the native Windows interface.*

## Run Doppler 0.3.1

Extract the entire ZIP to a local drive and open `Doppler.exe` as your regular user. Keep `doppler-probe` beside the executable. Windows monitoring works on its own.

The portable build was tested on Windows 11 x64 and uses the Microsoft Visual C++ x64 runtime. The Linux probe needs x86-64, glibc 2.34 or later and standard WSL drive mounts such as `/mnt/c`.

Open your usual WSL distribution. Doppler asks WSL for running version 2 distributions and starts a short-lived probe as the default Linux user in each. Polling can keep a distribution active. If you shut one down between discovery and the probe launch, WSL may restart it. Switch off **Monitor WSL 2** in Settings before shutting down a distribution if that matters.

## Find a dev server

1. Open **TCP ports** with **Ctrl+7**, press **Ctrl+F**, then type `3000`. Windows and WSL can have different owners for the same port. Check the environment and bound address.
2. Select a row to inspect the process. Use **Esc** to return to the same search. **Ctrl+C** on a highlighted listener copies the address and port.
3. Select the agent name in the **Agent** column to see its process tree. In narrower windows, open the process and choose **Go to agent session** from its context menu.
4. Choose **Activity → Left running** to check for processes that survived their parent. Some background services do this intentionally.

![TCP listeners with Windows and WSL owners, projects and bound addresses](docs/ports.png)

**TCP ports** lists IPv4 and IPv6 listeners that the current user can attribute to a process. Permissions, network namespaces and sampling limits can hide listeners. The arrow beside a loopback or wildcard listener tries HTTP on Windows loopback in your default browser. Use it for known web servers. Doppler does not probe the protocol or verify WSL forwarding.

### Follow an agent or a project

**Agent sessions** groups a recognized agent and its descendants under the outermost agent in each process tree. Doppler recognizes `codex`, `claude`, `opencode`, `aider`, `gemini`, `copilot`, `cursor-agent` and `goose`, including Windows executables. These groups describe OS processes. A single process can serve multiple chats, and a generic launcher such as `node` can hide the agent name.

**Projects** groups WSL tasks by Git worktree. The probe walks upward from each readable working directory looking for a `.git` file or directory. It reports the folder name and a worktree identifier. Children can inherit a parent's project. Two checkouts with the same folder name can appear separately. Select a project or agent to see its processes, then click the port total to narrow the TCP view.

![A Node process in the selected agent tree with its resource history, parent and port](docs/inspect.png)

### Investigate a spike

In **Performance**, click a point on the CPU, memory, WSL memory or GPU chart. **Enter** opens the highest sample in the visible range. The panel keeps the recorded values while monitoring continues. Switch between the two rankings, then choose **Inspect** beside a process that's still running.

![A CPU peak with the highest recorded process readings at that instant](docs/timeline.png)

**Activity** records observed starts, exits, newly detected TCP listeners and children that outlive a previously observed parent. Open an exited task to see its last sampled values. The event time is when Doppler observed the change. Polling can miss short-lived processes and bursts. The app keeps up to 384 events and 128 surviving children in memory.

### Find processes using a file

Press **Ctrl+O** and select a local file. Doppler asks [Windows Restart Manager](https://learn.microsoft.com/en-us/windows/win32/api/restartmanager/nf-restartmanager-rmgetlist) for applications using it and matches results by PID and creation time. Select a match to inspect it. Windows can omit file users. The lookup excludes mapped drives, links, junctions, cloud placeholders and paths of 260 UTF-16 units or more. It never closes a file handle in another process.

For a build script, pass one absolute local path to `--file-users`. This lookup skips WSL and returns a JSON object with `users` and `error`. A reported owner with no matching live PID and creation time has `live` set to false and an empty name. An empty list cannot guarantee that the file is unlocked. Command-line arguments may appear in shell history.

```powershell
$owners = .\Doppler.exe --file-users 'C:\build\app.dll' | ConvertFrom-Json
if ($owners.error) { throw $owners.error }
$owners.users | Format-Table name, pid, live
```

## Work with the process list

Choose **View options → Choose columns** to save a custom layout. The process name stays visible. Eleven optional fields include parent, threads, GPU, VRAM and TCP ports. Click a heading to sort and click again to reverse. The sidebar scopes results to Windows, WSL or one distribution.

* **Process tree** groups children under their parents within each environment. Use the chevron to collapse a branch. A text search temporarily flattens the tree.
* **Applications** totals CPU, memory and I/O by executable name within each environment. A `≥` marks a partial I/O total. Hover the row to check coverage. Different paths can share an executable name. Windows names ignore ASCII case.
* **Process details** follows the selected process as rows reorder. Click the PID or executable path to copy it. Right-click a row to see its actions. You can pin up to eight running processes for the current session. Taller windows show more pins.

Ending a task can lose unsaved work. Doppler asks for confirmation and rechecks the start time. Windows force-quits the selected process after checking the logon session and rejecting protected, critical or elevated targets. Linux requires a matching unprivileged user and sends SIGTERM through a pidfd. The process can handle or ignore that signal.

### Search

With **Ctrl+L**, insert a filter and edit it. Combine terms with a process name, environment or Git folder. Plain numbers can match part of a PID in Processes. In TCP ports, a number by itself selects the exact port.

| Query | Matches |
| --- | --- |
| `port:5173` | Processes listening on port 5173 |
| `os:wsl has:port` | WSL processes with a known TCP listener |
| `project:server mem>500mb` | Processes in matching Git folders using more than 500 MiB |
| `gpu>1% vram>=1gb` | Windows processes above both graphics thresholds |
| `os:windows io>=1mb` | Windows processes transferring at least 1 MiB/s |
| `chrome mem>500mb cpu>1%` | Chrome processes above both thresholds |
| `pid:1234` or `ppid:1234` | A specific PID or its children |

Use `>`, `>=`, `<` or `<=` and a decimal point. CPU and GPU use percentages. Memory, VRAM and I/O accept KiB, MiB and GiB, with MiB as the default. KB, MB and GB also use powers of 1024. Keep each filter together without internal spaces. Missing readings do not match a threshold. Activity uses plain text search.

### Keyboard

Press **Ctrl+Shift+P** and type part of a command, such as `sort vram`, `file` or `gpu history`.

![Command search with page, tool and view shortcuts](docs/commands.png)

| Shortcut | Action |
| --- | --- |
| Ctrl+1 / 2 / 3 / 4 | Processes, Performance, Agent sessions, Containers |
| Ctrl+5 / 6 / 7 / 8 | Settings, Projects, TCP ports, Activity |
| Ctrl+F or Ctrl+K | Focus search |
| Ctrl+O / Ctrl+L | Look up a file or insert a filter |
| Esc | Dismiss, return to the previous view or clear a filter |
| ↑ / ↓, Home / End, PgUp / PgDn | Move the selection |
| ← / → | Collapse or expand a branch, change graphs or switch tabs |
| Enter | Open the highlighted item, inspect a peak or activate a focused control |
| Ctrl+C / Ctrl+D | Copy the selected PID or toggle its pin outside search |
| Shift+F10 | Open the selected process menu |
| Tab / Shift+Tab | Move focus between controls |
| Space / F5 | Pause or resume monitoring, or request fresh samples |
| Delete | Ask for confirmation before ending the selected task |
| F1 | Show keyboard shortcuts |

## PowerShell

Pipe the output because the Windows build uses the GUI subsystem. These commands collect fresh samples independently of the desktop window and its settings.

```powershell
$report = .\Doppler.exe --json --query 'port:3000' | ConvertFrom-Json
$report.sessions | Format-Table environment, name, root_pid, project, pids, ports
$report.sources | ForEach-Object {
    $environment = $_.name
    if ($_.error) { Write-Warning $_.error }
    $_.rows | Select-Object @{n='Environment';e={$environment}}, name, pid, ppid, memory
}

$gpu = .\Doppler.exe --json --windows-only --query 'gpu>1%' | ConvertFrom-Json
$gpu.sources[0].rows | Sort-Object gpu -Descending | Format-Table name, pid, gpu, vram
```

Omit `--query` to include all processes. Use `--windows-only` to skip WSL discovery. Invalid filters return a nonzero exit code. The report includes `sources`, `performance`, `sessions` and `projects`. The source-level counters cover the whole environment. Group totals, PIDs and ports cover matching processes. A session can identify a root outside the filter. Project groups have no single root and use zero for the root PID and stamp.

Memory values are bytes. Row fields `io_read` and `io_write` are bytes per second. Unavailable I/O, GPU and VRAM readings use `-1`. Preserve the full integer precision of process stamps and project IDs. Review the report before sharing it because it can contain process names, project names and bound addresses.

## Interpreting the numbers

* Windows memory per process is the working set. Linux reports resident memory from `/proc`. Shared pages can appear more than once. Windows physical memory already includes memory used by the WSL virtual machine. The blue row bars are relative to the largest memory value in the filtered list.
* CPU percentages use the capacity of the host or guest. Windows compares consecutive samples. The Linux probe measures a 150 ms interval and polls at most once every two seconds. Samples can arrive at different times.
* Each CPU sparkline uses its own vertical scale. Doppler retains up to 24 samples per accessible process for the first 8,192 tracked tasks in each environment. The selected process can accumulate up to 60 samples. The history is kept in memory and discarded when the app exits.
* **I/O** adds read and write transfer rates. Windows uses [process I/O counters](https://learn.microsoft.com/en-us/windows/win32/api/winnt/ns-winnt-io_counters). Linux uses [rchar and wchar](https://man7.org/linux/man-pages/man5/proc_pid_io.5.html), which can include counters from children that the parent has waited for. Transfers can include cache hits, pipes and other non-disk activity. **Disk** in Performance measures physical disks separately. Some WSL kernels omit `/proc/<pid>/io`. Doppler shows a dash for unavailable readings.
* **Performance** retains up to 60 readings per series. Choose 15, 30 or 60 samples, then hover to see a reading and its age relative to the newest sample. Points are spaced by sample number. WSL memory and guest CPU come from the first distribution with valid counters. The network chart sums Windows interfaces, including virtual ones. GPU shows the busiest engine. Per-process GPU figures may refer to different engines and cannot be summed. VRAM is dedicated GPU memory. Driver support and permissions affect coverage. Each ranking stores up to eight readable processes with positive readings per sample.
* **Settings** controls refresh speed, always-on-top, minimize-to-tray, WSL sampling and a memory warning at 90%. The warning resets below 85%.

## Optional Docker view

**Containers** queries the local Windows Docker named pipe through Docker Desktop's CLI. Set `DOPPLER_DOCKER_EXE` to an absolute path ending in `docker.exe` for a custom installation. Click a container to view recent logs, start it or stop it. Changes require confirmation. This version was tested with a substitute CLI and still needs verification with a running Docker engine.

## Build from source

Use Blood 0.0.24 with its native build tools on both Windows and WSL. Check out the repository on a local Windows drive. From PowerShell in the repository root, run

```powershell
.\tools\build.ps1 -Distribution Ubuntu
.\tests\smoke.ps1 -Distribution Ubuntu -ExpectedVersion 0.3.1
.\tests\file-users.ps1
.\tools\pack.ps1 -Version 0.3.1
```

Omit `-Distribution` to build with the default distribution. To use an existing Linux binary, pass `-ProbeFile path\to\doppler-probe` instead. On Linux, `bash tools/build-linux.sh` builds the probe separately. The finished files go in `dist`. Run `blood test` and `blood lint` from the repository root on each platform.

From WSL, run `python3 tests/wsl-session.py /mnt/c/path/to/dist/Doppler.exe` to test a real local TCP listener, a parent process and Git worktree discovery through the Windows binary. This check needs Python 3 and Git. The CI scripts verify the Blood archives, test both platforms separately and check the extracted ZIP.

The `desktop` package draws a native Win32 window with GDI and GDI+. Windows sampling runs on a separate thread from WSL and Docker. Only the UI thread draws. Windows icons come from embedded resources on local fixed drives when available. The `host` package reads Windows counters and calls the WSL and Docker clients. The `probe` package reads Linux procfs. Both executables share the process schema in `model`.

### Measuring a build

From the repository root, run `.\tests\measure.ps1 -Folder .\dist` in a new PowerShell process. This opens a separate offscreen instance with a fresh settings path, a 1,800 × 1,150 pixel client area and the default two-second update interval. It samples the Windows GUI process for 60 seconds after a 12-second warmup. The figures exclude WSL and child processes. CPU utilization is relative to one logical processor.

Pass `-MessageBatches 60 -Warmup 8` to time 6,000 synchronous WM_NULL messages instead of the fixed duration run. This measures how quickly the UI thread services a message. The script reports its actual duration, including scheduler delays. Compare builds with the same active distributions and similar workloads.

Use `-Exercise -Seconds 600` for a separate endurance run. It cycles through page changes, keyboard navigation, pauses and three window sizes, then checks whether the window responds to messages. It only targets the instance launched by the script.

## Removal and license

Close the application and delete its folder. To clear saved preferences, remove `%LOCALAPPDATA%\Doppler\settings.json`. Doppler does not create a service, startup entry or scheduled task.

[MIT](LICENSE) © 2026 mdrzn. See the [Blood license](BLOOD-LICENSE.txt) and [third-party notices](THIRD-PARTY-NOTICES.md) for bundled components.
