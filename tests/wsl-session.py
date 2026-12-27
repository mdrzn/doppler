#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Run inside the default user account of a WSL 2 distribution.

Exercise the Windows executable, WSL launcher, Linux probe, and JSON output
against a temporary Git repository and a test process tree. No agent binary,
external network, administrator access or existing dev server is required.
"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile


def agent_root(pid):
    # Test runners can themselves be launched by a coding agent. Validate
    # the outermost ancestor independently using procfs status records.
    root = None
    while pid > 1:
        lines = Path(f"/proc/{pid}/status").read_text().splitlines()
        values = {k: v.strip() for k, v in (line.split(":", 1) for line in lines if ":" in line)}
        if values["Name"] in {"codex", "claude", "opencode", "aider", "gemini",
                               "copilot", "cursor-agent", "goose"}:
            root = (pid, values["Name"])
        pid = int(values["PPid"])
    return root


def main():
    if len(sys.argv) != 2 or not os.getenv("WSL_DISTRO_NAME"):
        raise SystemExit("Usage from WSL 2: python3 tests/wsl-session.py /mnt/c/.../Doppler.exe")
    exe = Path(sys.argv[1]).resolve(strict=True)
    with tempfile.TemporaryDirectory(prefix="doppler-worktree-") as tmp:
        repo = Path(tmp)
        subprocess.run(["git", "init", "--quiet", tmp], check=True)
        server = repo / "listener.py"
        server.write_text(
            "import os, socket, sys, select\n"
            "with socket.socket() as sock:\n"
            "    sock.bind(('127.0.0.1', 0))\n"
            "    sock.listen(1)\n"
            "    print(os.getpid(), sock.getsockname()[1], flush=True)\n"
            "    select.select([sys.stdin], [], [], 25)\n"
        )
        # A shebang gives this fixture a known process name in /proc.
        # The outer shell must stay alive while its Python child listens.
        agent = repo / "codex"
        agent.write_text('#!/bin/sh\npython3 listener.py\nexit $?\n')
        agent.chmod(0o700)
        with subprocess.Popen([agent], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                              cwd=repo, text=True) as parent:
            try:
                child, port = map(int, parent.stdout.readline().split())
                query = f"os:wsl pid:{child} port:{port}"
                data = subprocess.run([exe, "--json", "--query", query], check=True,
                                      stdout=subprocess.PIPE, timeout=20)
                report = json.loads(data.stdout)
                distro = os.environ["WSL_DISTRO_NAME"]
                source, = [s for s in report["sources"] if s["name"] == distro]
                if source["error"]:
                    raise SystemExit("Probe error in the test distribution")
                row, = source["rows"]
                if row["pid"] != child or row["ppid"] != parent.pid:
                    raise SystemExit("Incorrect listener PID or parent")
                if not any(ep["address"] == "127.0.0.1" and ep["port"] == port
                           for ep in row["listeners"]):
                    raise SystemExit("Test listener missing")
                session, = [s for s in report["sessions"] if s["environment"] == distro]
                project, = [p for p in report["projects"] if p["environment"] == distro]
                if session["pids"] != [child] or port not in session["ports"]:
                    raise SystemExit("Session does not contain the listener")
                if (session["root_pid"], session["name"]) != agent_root(parent.pid):
                    raise SystemExit("Incorrect session root")
                nested = session["root_pid"] != parent.pid
                if (project["pids"] != [child] or project["project"] != repo.name
                        or not row["project_id"] or project["project_id"] != row["project_id"]):
                    raise SystemExit("Git worktree mismatch")
            finally:
                parent.stdin.close()
                parent.wait(timeout=30)
        kind = "nested" if nested else "direct"
        print(f"Verified Windows to WSL listener, parent, {kind} session and Git worktree.")


if __name__ == "__main__":
    main()
