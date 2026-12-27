# Doppler 0.3.1

The Linux probe now checks the executable name when a process reports itself as `MainThread`. Node.js development servers appear as `node` or `nodejs` in the process list and TCP view. Custom process titles are preserved. The TCP walkthrough now includes the shortcut to focus search.

# Doppler 0.3.0

This release adds ways to trace a local dev server back to its process, coding agent and WSL Git worktree. Extract the full ZIP to a new folder so the Windows executable and Linux probe use the same schema.

## Process inspection

- Open **TCP ports** with **Ctrl+7** to look up listening IPv4 and IPv6 sockets. Select the owner, copy the endpoint or open a known web service on loopback.
- **Agent sessions** groups descendants under their outermost agent. **Projects** separates WSL worktrees even when two directories have the same name.
- **Activity** records observed starts and exits, newly detected listeners and children that kept running after a parent exited. You can inspect the last observation of an exited task.
- Click a CPU, memory, WSL memory or GPU chart to inspect up to eight processes at a recorded sample. Press **Enter** to inspect the visible peak.
- **Ctrl+O** lists applications that Windows Restart Manager associates with a selected local file.

## Controls and automation

- **Ctrl+Shift+P** opens command search. **View options** lets you save a column layout, including GPU, dedicated video memory and TCP ports.
- Combine filters such as `os:wsl has:port`, `port:3000` or `gpu>1% vram>1gb`.
- `--json` adds session and project summaries. It accepts `--query` and `--windows-only`. Use `--file-users` with an absolute Windows path for a separate JSON file lookup.
- The build scripts now package the portable files and a SHA-256 checksum. The Linux and Windows checks cover listener ownership, file use and the extracted ZIP.

## Coverage

Windows 11 x64 and Ubuntu under WSL 2 were tested locally. Monitoring is sampled, and permissions or unsupported counters may hide processes, listeners or usage. Agent attribution follows process names and ancestry. The optional Docker view still needs a test with a live Docker engine.
