# SPDX-License-Identifier: MIT
# Measure only the GUI process. WSL, the Linux probe and the terminal running
# this script are outside that process. Use a separate run for each build.
[CmdletBinding()]
param(
    [string] $Folder,
    [ValidateRange(10,3600)][int] $Seconds = 60,
    [ValidateRange(3,60)][int] $Warmup = 12,
    [ValidateRange(0,600)][int] $MessageBatches = 0,
    [switch] $Exercise
)
$ErrorActionPreference = 'Stop'
if ($Exercise -and $MessageBatches) { throw 'Run navigation and message latency tests separately.' }
if (!$Folder) { $Folder = Join-Path (Split-Path -Parent $PSScriptRoot) 'dist' }
$Folder = (Resolve-Path -LiteralPath $Folder).ProviderPath
$exe = Get-Item -LiteralPath (Join-Path $Folder 'Doppler.exe')
$probe = Get-Item -LiteralPath (Join-Path $Folder 'doppler-probe')
if (-not ('DopplerBench' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Diagnostics;
using System.Text;
using System.Runtime.InteropServices;
public static class DopplerBench {
    [DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr w,int msg,IntPtr wp,IntPtr lp,int flags,int ms,out IntPtr value);
    delegate bool Callback(IntPtr window, IntPtr param);
    [StructLayout(LayoutKind.Sequential)] struct Rect { public int x, y, right, bottom; }
    [DllImport("user32.dll")] static extern bool EnumThreadWindows(int tid, Callback cb, IntPtr param);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr w, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr w, out int pid);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr w, out Rect r);
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr w, out Rect r);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr w,IntPtr prev,int x,int y,int width,int height,int flags);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr w,int msg,IntPtr wp,IntPtr lp);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr w);
    [DllImport("user32.dll")] public static extern int GetGuiResources(IntPtr hProcess,int flags);
    [DllImport("user32.dll")] public static extern int GetDpiForWindow(IntPtr w);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr dpi);

    static bool Owned(IntPtr w, int pid) {
        int owner;
        var name = new StringBuilder(128);
        return GetWindowThreadProcessId(w, out owner) != 0 && owner == pid
            && GetClassName(w,name,128) > 0 && name.ToString() == "DopplerWindow";
    }
    public static IntPtr Find(Process p) {
        IntPtr found = IntPtr.Zero;
        foreach (ProcessThread t in p.Threads) {
            EnumThreadWindows(t.Id, delegate(IntPtr w, IntPtr param) {
                if (Owned(w,p.Id)) { found = w; return false; }
                return true;
            }, IntPtr.Zero);
            if (found != IntPtr.Zero) break;
        }
        return found;
    }
    public static bool ShowOffscreen(IntPtr w, int pid) {
        if (!Owned(w,pid)) return false;
        IntPtr old = SetThreadDpiAwarenessContext(new IntPtr(-4));
        try {
            Rect outer, client;
            if (!GetWindowRect(w,out outer) || !GetClientRect(w,out client)) return false;
            int width = 1800 + outer.right - outer.x - client.right;
            int height = 1150 + outer.bottom - outer.y - client.bottom;
            return SetWindowPos(w,IntPtr.Zero,-26000,-26000,width,height,0x54)
                && IsWindowVisible(w) && GetClientRect(w,out client)
                && client.right == 1800 && client.bottom == 1150;
        } finally { if (old != IntPtr.Zero) SetThreadDpiAwarenessContext(old); }
    }
    // Exercise only the window created by this run. Keep the desktop
    // pointer, foreground window and physical keyboard state untouched.
    public static bool Resize(IntPtr w, int pid, int width, int height) {
        if (!Owned(w,pid)) return false;
        IntPtr old = SetThreadDpiAwarenessContext(new IntPtr(-4));
        try { return SetWindowPos(w,IntPtr.Zero,-26000,-26000,width,height,20); }
        finally { if (old != IntPtr.Zero) SetThreadDpiAwarenessContext(old); }
    }
    public static void Click(IntPtr w, int pid, int x, int y) {
        if (!Owned(w,pid)) throw new InvalidOperationException("Window ownership changed");
        int dpi = GetDpiForWindow(w);
        var lp = new IntPtr((x*dpi/96) | ((y*dpi/96) << 16));
        if (!PostMessage(w,0x201,new IntPtr(1),lp) || !PostMessage(w,0x202,IntPtr.Zero,lp))
            throw new InvalidOperationException("Could not post a click");
    }
    public static void Key(IntPtr w, int pid, int key) {
        if (!Owned(w,pid) || !PostMessage(w,0x100,new IntPtr(key),IntPtr.Zero))
            throw new InvalidOperationException("Could not post a keystroke");
    }
    public static void Close(IntPtr w, int pid) {
        if (Owned(w,pid)) PostMessage(w,16,IntPtr.Zero,IntPtr.Zero);
    }
}
'@
}
$old = $env:LOCALAPPDATA
try {
    # Use Doppler's defaults in a fresh profile. No saved user preferences.
    $env:LOCALAPPDATA = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
    $app = Start-Process -FilePath $exe.FullName -WorkingDirectory $Folder -WindowStyle Hidden -PassThru
} finally {
    $env:LOCALAPPDATA = $old
}
$win = [IntPtr]::Zero
try {
    for ($i=0; $i -lt 100; $i++) {
        Start-Sleep -Milliseconds 100
        $app.Refresh()
        if ($app.HasExited) { throw 'Doppler exited during startup' }
        $win = [DopplerBench]::Find($app)
        if ($win -ne [IntPtr]::Zero) { break }
    }
    if ($win -eq [IntPtr]::Zero) { throw "Window not found for PID $($app.Id)" }
    Start-Sleep -Milliseconds 1200
    if (![DopplerBench]::ShowOffscreen($win,$app.Id)) { throw 'Could not set the test client size to 1800 x 1150' }
    Start-Sleep -Seconds $Warmup
    $app.Refresh()
    $startCpu = $app.TotalProcessorTime.TotalSeconds
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $latency = [Collections.Generic.List[double]]::new()
    $batches = if ($MessageBatches) { $MessageBatches } else { $Seconds }
    $samples = for ($i=0; $i -lt $batches; $i++) {
        if ($MessageBatches) {
            # WM_NULL has no application action. Measure the window thread's
            # response after each sleep, independent of the desktop pointer.
            for ($j=0; $j -lt 100; $j++) {
                [Threading.Thread]::Sleep(8)
                $reply = [IntPtr]::Zero
                $tick = [Diagnostics.Stopwatch]::StartNew()
                $ok = [DopplerBench]::SendMessageTimeout($win,0,[IntPtr]::Zero,[IntPtr]::Zero,2,1000,[ref]$reply)
                $latency.Add($tick.Elapsed.TotalMilliseconds)
                if ($ok -eq [IntPtr]::Zero) { throw 'Message failed or timed out' }
            }
        } else { Start-Sleep -Seconds 1 }
        $app.Refresh()
        if ($app.HasExited) { throw 'Doppler exited unexpectedly' }
        if ($Exercise -and ($i % 2) -eq 0) {
            # One cycle spans 40 iterations. Use sidebar controls and
            # navigation keys only. No process action is ever confirmed.
            $j = $i % 40
            $cycle = [int]([Math]::Floor($i/40))%3
            if ($j -eq 0) {
                [DopplerBench]::Key($win,$app.Id,27)
                $width = @(1220,1920,4620)[$cycle]
                if (![DopplerBench]::Resize($win,$app.Id,$width,1260)) {throw 'Resize failed'}
            }
            if ($j -in 0,10,14,20,24,28,32,36) {
                [DopplerBench]::Key($win,$app.Id,27)
                $row = @{0=80;10=121;14=162;20=205;24=243;28=287;32=82;36=82}
                [DopplerBench]::Click($win,$app.Id,34,$row[$j])
            }
            if ($j -in 2,16,30) { [DopplerBench]::Key($win,$app.Id,40) }
            if ($j -in 4,18) { [DopplerBench]::Key($win,$app.Id,34) }
            if ($j -eq 6) { [DopplerBench]::Key($win,$app.Id,93) }
            if ($j -in 8,22,26) { [DopplerBench]::Key($win,$app.Id,27) }
            if ($j -eq 12) { [DopplerBench]::Key($win,$app.Id,13) }
            if ($j -in 22,26) { [DopplerBench]::Key($win,$app.Id,40) }
            if ($j -eq 34) { [DopplerBench]::Key($win,$app.Id,112) }
            if ($j -eq 36) { [DopplerBench]::Key($win,$app.Id,32) }
            if ($j -eq 38) { [DopplerBench]::Key($win,$app.Id,116) }
            $v = [IntPtr]::Zero
            $ok=[DopplerBench]::SendMessageTimeout($win,0,[IntPtr]::Zero,[IntPtr]::Zero,2,2500,[ref]$v)
            if ($ok -eq [IntPtr]::Zero) {throw "Window blocked at step $i"}
        }
        [pscustomobject]@{
            PrivateMiB = $app.PrivateMemorySize64 / 1MB
            WorkingMiB = $app.WorkingSet64 / 1MB
            Handles = $app.HandleCount
            Gdi = [DopplerBench]::GetGuiResources($app.Handle,0)
        }
    }
    $elapsed = $clock.Elapsed.TotalSeconds
    $cpu = $app.TotalProcessorTime.TotalSeconds - $startCpu
    $measurement = [ordered]@{
        Version = $exe.VersionInfo.ProductVersion
        Exercise = [bool]$Exercise
        AppBytes = $exe.Length
        ProbeBytes = $probe.Length
        Dpi = [DopplerBench]::GetDpiForWindow($win)
        SamplingSeconds = [Math]::Round($elapsed,2)
        PrivateMiBMean = [Math]::Round(($samples | Measure-Object PrivateMiB -Average).Average,2)
        WorkingMiBMean = [Math]::Round(($samples | Measure-Object WorkingMiB -Average).Average,2)
        PeakHandles = ($samples | Measure-Object Handles -Maximum).Maximum
        PeakGdi = ($samples | Measure-Object Gdi -Maximum).Maximum
        CpuSeconds = [Math]::Round($cpu,3)
        OneCorePercent = [Math]::Round(100*$cpu/$elapsed,2)
    }
    if ($latency.Count) {
        $latency.Sort()
        $measurement.Requests = $latency.Count
        $measurement.PeakMs = $latency[$latency.Count-1]
        $measurement.P99Ms = $latency[[int]($latency.Count*0.99)-1]
        $measurement.Over16ms = @($latency | Where-Object { $_ -gt 16 }).Count
    }
    [pscustomobject]$measurement
} finally {
    if (!$app.HasExited) {
        if ($win -eq [IntPtr]::Zero) { $win = [DopplerBench]::Find($app) }
        [DopplerBench]::Close($win,$app.Id)
        if (!$app.WaitForExit(8000)) { Write-Warning "Doppler PID $($app.Id) has not yet closed" }
    }
    $app.Dispose()
}
