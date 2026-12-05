<#
  popup-front.ps1 — traz um popup do Zebar para a frente e o deixa no topo.
  O Windows bloqueia foco de processos novos (foreground lock); usamos
  AttachThreadInput, o mesmo truque do PowerToys.
    popup-front.ps1 -Title 'Zebar - my-topbar / monitor-popup'
#>
param(
  [string]$Title = 'Zebar - my-topbar / monitor-popup',
  [int]$TimeoutMs = 4000
)

if (-not ('ZebarPopup.Native' -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;

namespace ZebarPopup {
  public static class Native {
    public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint attach, uint attachTo, bool doAttach);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();

    public static bool IsForeground(IntPtr h) { return GetForegroundWindow() == h; }

    public static IntPtr FindByTitle(string title) {
      IntPtr found = IntPtr.Zero;
      EnumWindows(delegate (IntPtr h, IntPtr l) {
        var sb = new StringBuilder(512);
        GetWindowTextW(h, sb, 512);
        if (sb.ToString() == title) { found = h; return false; }
        return true;
      }, IntPtr.Zero);
      return found;
    }

    public static bool Raise(IntPtr h) {
      const uint swp = 0x0001 | 0x0002 | 0x0040;
      ShowWindow(h, 5);
      SetWindowPos(h, new IntPtr(-1), 0, 0, 0, 0, swp);

      IntPtr fg = GetForegroundWindow();
      uint pid;
      uint fgThread = GetWindowThreadProcessId(fg, out pid);
      uint myThread = GetCurrentThreadId();
      bool ok = false;
      if (fgThread != 0 && fgThread != myThread) {
        AttachThreadInput(myThread, fgThread, true);
        ok = SetForegroundWindow(h);
        BringWindowToTop(h);
        SetFocus(h);
        AttachThreadInput(myThread, fgThread, false);
      } else {
        ok = SetForegroundWindow(h);
      }
      return ok || GetForegroundWindow() == h;
    }
  }
}
"@
}

$deadline = (Get-Date).AddMilliseconds($TimeoutMs)
$h = [IntPtr]::Zero
while ((Get-Date) -lt $deadline) {
  $h = [ZebarPopup.Native]::FindByTitle($Title)
  if ($h -ne [IntPtr]::Zero) { break }
  Start-Sleep -Milliseconds 120
}
if ($h -eq [IntPtr]::Zero) { exit 1 }

# O Windows devolve o foco quando a WebView termina de carregar; por isso exige
# que o popup fique em primeiro plano em duas checagens seguidas.
$limit = (Get-Date).AddSeconds(7)
$stable = 0
while ((Get-Date) -lt $limit -and $stable -lt 2) {
  if ([ZebarPopup.Native]::IsForeground($h)) { $stable++ }
  else { $stable = 0; [void][ZebarPopup.Native]::Raise($h) }
  Start-Sleep -Milliseconds 400
}
if ($stable -ge 2) { exit 0 }
exit 2
