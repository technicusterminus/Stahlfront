# Startet Godot für Bildproben unsichtbar und stumm: auf einem eigenen Windows-Desktop, den niemand sieht.
# Das Fenster kann dort weder aufblitzen noch den Tastaturfokus stehlen. Niedrige Priorität, Ton aus.
# Aufruf: powershell -File tools/godot_still.ps1 -Skript <probe.gd> [-Argumente "--autostart --seed=7"] [-Log <datei>] [-Sekunden 150]
# Ausgabe: "fenster-sichtbar=0" heisst, auf dem Arbeitsdesktop ist kein Fenster dieses Laufs erschienen.
param([Parameter(Mandatory=$true)][string]$Skript, [string]$Argumente = "--autostart --seed=7", [string]$Log = "$env:TEMP\godot_still.log", [int]$Sekunden = 150, [ValidateRange(0,240)][int]$Bildrate = 0, [switch]$NurKlasse)
$ErrorActionPreference = "Stop"
$gd = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_v*_win64.exe" | Sort-Object Name | Select-Object -Last 1).FullName
$projekt = Split-Path $PSScriptRoot -Parent
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public static class Still {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] struct SI { public int cb; public string r; public string desk; public string title; public int x,y,xs,ys,xc,yc,fill,flags; public short show, r2; public IntPtr r3,i,o,e; }
  [StructLayout(LayoutKind.Sequential)] struct PI { public IntPtr p,t; public int pid,tid; }
  delegate bool Cb(IntPtr h, IntPtr l);
  [DllImport("user32", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr CreateDesktopW(string n, IntPtr a, IntPtr b, int f, uint acc, IntPtr s);
  [DllImport("user32")] static extern bool CloseDesktop(IntPtr d);
  [DllImport("kernel32", CharSet=CharSet.Unicode, SetLastError=true)] static extern bool CreateProcessW(string a, StringBuilder c, IntPtr p, IntPtr t, bool inh, uint f, IntPtr env, string dir, ref SI si, out PI pi);
  [DllImport("kernel32")] static extern uint WaitForSingleObject(IntPtr h, uint ms);
  [DllImport("kernel32")] static extern bool TerminateProcess(IntPtr h, uint c);
  [DllImport("kernel32")] static extern bool GetExitCodeProcess(IntPtr h, out uint c);
  [DllImport("kernel32")] static extern bool CloseHandle(IntPtr h);
  [DllImport("user32")] static extern bool EnumWindows(Cb c, IntPtr l);
  [DllImport("user32")] static extern bool EnumDesktopWindows(IntPtr d, Cb c, IntPtr l);
  [DllImport("user32")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32")] static extern int GetWindowThreadProcessId(IntPtr h, out int pid);
  public static string Run(string cmd, string dir, int sec) {
    string name = "godot_still_" + System.Diagnostics.Process.GetCurrentProcess().Id;
    IntPtr d = CreateDesktopW(name, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
    if (d == IntPtr.Zero) throw new Exception("CreateDesktop " + Marshal.GetLastWin32Error());
    SI si = new SI(); si.cb = Marshal.SizeOf(typeof(SI)); si.desk = "winsta0\\" + name; PI pi;
    // CREATE_NO_WINDOW | BELOW_NORMAL_PRIORITY_CLASS
    if (!CreateProcessW(null, new StringBuilder(cmd), IntPtr.Zero, IntPtr.Zero, false, 0x08004000, IntPtr.Zero, dir, ref si, out pi)) { int e = Marshal.GetLastWin32Error(); CloseDesktop(d); throw new Exception("CreateProcess " + e); }
    int seen = 0, hidden = 0; bool timeout = true; DateTime end = DateTime.Now.AddSeconds(sec);
    Cb a = (h, l) => { int p; GetWindowThreadProcessId(h, out p); if (p == pi.pid && IsWindowVisible(h)) seen++; return true; };
    Cb b = (h, l) => { int p; GetWindowThreadProcessId(h, out p); if (p == pi.pid && IsWindowVisible(h)) hidden++; return true; };
    while (DateTime.Now < end) { EnumWindows(a, IntPtr.Zero); EnumDesktopWindows(d, b, IntPtr.Zero); if (WaitForSingleObject(pi.p, 20) == 0) { timeout = false; break; } }
    if (timeout) { TerminateProcess(pi.p, 1); WaitForSingleObject(pi.p, 5000); }
    uint code; GetExitCodeProcess(pi.p, out code); CloseHandle(pi.t); CloseHandle(pi.p); CloseDesktop(d);
    return "fenster-sichtbar=" + seen + " verborgen-gesehen=" + (hidden > 0 ? 1 : 0) + " zeitablauf=" + (timeout ? 1 : 0) + " exit=" + code;
  }
}
'@
if ($NurKlasse) { return }
# Auch bei simulierten Klicks bleiben Mausposition und Fokus des Arbeitsdesktops unberührt.
$takt = if ($Bildrate -gt 0) { "--fixed-fps $Bildrate" } else { "" }
[Still]::Run("`"$gd`" --path `"$projekt`" --audio-driver Dummy $takt --log-file `"$Log`" -s `"$Skript`" -- --nowarp $Argumente", $projekt, $Sekunden)
