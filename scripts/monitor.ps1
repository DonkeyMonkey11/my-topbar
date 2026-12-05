<#
  monitor.ps1 — lê e altera o monitor em uso (popup da barra).

  -Action info       -> JSON com monitores, modos disponíveis e tamanho de texto
  -Action setres     -> muda a resolução (-Device, -Width, -Height)
  -Action textsize   -> muda o "Tamanho do texto" do Windows (-Percent)
#>
param(
  [ValidateSet('info', 'setres', 'textsize', 'sethdr')]
  [string]$Action = 'info',
  [string]$Device,
  [int]$Width,
  [int]$Height,
  [int]$Percent,
  [int]$On = -1
)

$ErrorActionPreference = 'Stop'

if (-not ('MonitorNative.Api' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;

namespace MonitorNative {
  public static class Api {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct DISPLAY_DEVICE {
      public int cb;
      [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
      [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
      public int StateFlags;
      [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
      [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct DEVMODE {
      [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
      public short dmSpecVersion;
      public short dmDriverVersion;
      public short dmSize;
      public short dmDriverExtra;
      public int dmFields;
      public int dmPositionX;
      public int dmPositionY;
      public int dmDisplayOrientation;
      public int dmDisplayFixedOutput;
      public short dmColor;
      public short dmDuplex;
      public short dmYResolution;
      public short dmTTOption;
      public short dmCollate;
      [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
      public short dmLogPixels;
      public int dmBitsPerPel;
      public int dmPelsWidth;
      public int dmPelsHeight;
      public int dmDisplayFlags;
      public int dmDisplayFrequency;
      public int dmICMMethod;
      public int dmICMIntent;
      public int dmMediaType;
      public int dmDitherType;
      public int dmReserved1;
      public int dmReserved2;
      public int dmPanningWidth;
      public int dmPanningHeight;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern bool EnumDisplayDevices(string device, uint devNum, ref DISPLAY_DEVICE dd, uint flags);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern bool EnumDisplaySettings(string device, int modeNum, ref DEVMODE dm);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int ChangeDisplaySettingsEx(string device, ref DEVMODE dm, IntPtr hwnd, uint flags, IntPtr param);

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int x; public int y; }

    [DllImport("user32.dll")]
    public static extern IntPtr MonitorFromPoint(POINT pt, uint flags);

    [DllImport("Shcore.dll")]
    public static extern int GetDpiForMonitor(IntPtr hmon, int dpiType, out uint dpiX, out uint dpiY);

    [DllImport("user32.dll")]
    public static extern bool SetProcessDPIAware();
    // fix abaixo mantém a assinatura única(IntPtr hmon, int dpiType, out uint dpiX, out uint dpiY);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint msg, IntPtr wParam, string lParam, uint flags, uint timeout, out IntPtr result);

    public static DISPLAY_DEVICE NewDevice() {
      DISPLAY_DEVICE dd = new DISPLAY_DEVICE();
      dd.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
      return dd;
    }

    public static DEVMODE NewMode() {
      DEVMODE dm = new DEVMODE();
      dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
      return dm;
    }
  }

  // HDR (advanced color) via DisplayConfig. Só existe API pública por caminho
  // ativo; com um monitor, o caminho 0 é ele.
  [StructLayout(LayoutKind.Sequential)]
  public struct LUID { public uint LowPart; public int HighPart; }

  [StructLayout(LayoutKind.Sequential)]
  public struct PATH_SOURCE_INFO {
    public LUID adapterId; public uint id; public uint modeInfoIdx; public uint statusFlags;
  }

  [StructLayout(LayoutKind.Sequential)]
  public struct RATIONAL { public uint Numerator; public uint Denominator; }

  [StructLayout(LayoutKind.Sequential)]
  public struct PATH_TARGET_INFO {
    public LUID adapterId; public uint id; public uint modeInfoIdx; public uint outputTechnology;
    public uint rotation; public uint scaling; public RATIONAL refreshRate; public uint scanLineOrdering;
    public int targetAvailable; public uint statusFlags;
  }

  [StructLayout(LayoutKind.Sequential)]
  public struct PATH_INFO { public PATH_SOURCE_INFO sourceInfo; public PATH_TARGET_INFO targetInfo; public uint pad; }

  [StructLayout(LayoutKind.Sequential)]
  public struct DEVICE_INFO_HEADER {
    public uint type; public uint size; public LUID adapterId; public uint id;
  }

  [StructLayout(LayoutKind.Sequential)]
  public struct GET_ADVANCED_COLOR_INFO {
    public DEVICE_INFO_HEADER header;
    public uint value;
    public uint colorEncoding;
    public uint bitsPerColor;
    public uint reserved;
  }

  [StructLayout(LayoutKind.Sequential)]
  public struct SET_ADVANCED_COLOR_STATE {
    public DEVICE_INFO_HEADER header;
    public uint value;
  }

  public static class Hdr {
    const uint QDC_ONLY_ACTIVE_PATHS = 0x00000002;
    const uint GET_ADVANCED_COLOR_INFO_TYPE = 9;
    const uint SET_ADVANCED_COLOR_STATE_TYPE = 10;

    [DllImport("user32.dll")] static extern int GetDisplayConfigBufferSizes(uint flags, out uint numPath, out uint numMode);
    [DllImport("user32.dll")] static extern int QueryDisplayConfig(uint flags, ref uint numPath, [Out] PATH_INFO[] paths, ref uint numMode, [Out] byte[] modes, IntPtr currentTopologyId);
    [DllImport("user32.dll")] static extern int DisplayConfigGetDeviceInfo(ref GET_ADVANCED_COLOR_INFO info);
    [DllImport("user32.dll")] static extern int DisplayConfigSetDeviceInfo(ref SET_ADVANCED_COLOR_STATE info);

    static PATH_INFO[] Paths() {
      uint numPath, numMode;
      int err = GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, out numPath, out numMode);
      if (err != 0) throw new Exception("GetDisplayConfigBufferSizes: " + err);
      var paths = new PATH_INFO[numPath];
      var modes = new byte[numMode * 64];
      err = QueryDisplayConfig(QDC_ONLY_ACTIVE_PATHS, ref numPath, paths, ref numMode, modes, IntPtr.Zero);
      if (err != 0) throw new Exception("QueryDisplayConfig: " + err);
      if (numPath < paths.Length) Array.Resize(ref paths, (int)numPath);
      return paths;
    }

    // [suportado, ligado, bitsPorCor]
    public static int[] State() {
      var paths = Paths();
      if (paths.Length == 0) return new int[] { 0, 0, 0 };
      var p = paths[0];
      var ac = new GET_ADVANCED_COLOR_INFO();
      ac.header.type = GET_ADVANCED_COLOR_INFO_TYPE;
      ac.header.size = 32u;
      ac.header.adapterId = p.targetInfo.adapterId;
      ac.header.id = p.targetInfo.id;
      if (DisplayConfigGetDeviceInfo(ref ac) != 0) return new int[] { 0, 0, 0 };
      return new int[] {
        (ac.value & 1) != 0 ? 1 : 0,
        (ac.value & 2) != 0 ? 1 : 0,
        (int)ac.bitsPerColor
      };
    }

    public static int Set(bool enable) {
      var paths = Paths();
      if (paths.Length == 0) return 87;
      var p = paths[0];
      var st = new SET_ADVANCED_COLOR_STATE();
      st.header.type = SET_ADVANCED_COLOR_STATE_TYPE;
      st.header.size = (uint)Marshal.SizeOf(typeof(SET_ADVANCED_COLOR_STATE));
      st.header.adapterId = p.targetInfo.adapterId;
      st.header.id = p.targetInfo.id;
      st.value = enable ? 1u : 0u;
      return DisplayConfigSetDeviceInfo(ref st);
    }
  }
}
'@
}

[void][MonitorNative.Api]::SetProcessDPIAware()

function Get-TextScale {
  $v = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Accessibility' -Name 'TextScaleFactor' -ErrorAction SilentlyContinue).TextScaleFactor
  if (-not $v) { return 100 }
  return [int]$v
}

function Get-Ppi([string]$DeviceName, [int]$WidthPx) {
  # Tamanho físico vem do EDID exposto pelo WMI (cm); PPI = largura / (cm/2.54).
  try {
    $mon = [MonitorNative.Api]::NewDevice()
    $vendor = ''
    if ([MonitorNative.Api]::EnumDisplayDevices($DeviceName, 0, [ref]$mon, 0) -and $mon.DeviceID) {
      $parts = $mon.DeviceID -split '\\'
      if ($parts.Count -gt 1) { $vendor = $parts[1] }
    }
    $params = Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBasicDisplayParams -ErrorAction Stop
    $sel = $null
    if ($vendor) { $sel = $params | Where-Object { $_.InstanceName -like "*$vendor*" } | Select-Object -First 1 }
    if (-not $sel) { $sel = $params | Select-Object -First 1 }
    $cm = [double]$sel.MaxHorizontalImageSize
    if (-not $cm -or $cm -le 0) { return $null }
    return [int][math]::Round($WidthPx / ($cm / 2.54))
  } catch {
    return $null
  }
}

function Get-Scale($dm) {
  try {
    $pt = New-Object MonitorNative.Api+POINT
    $pt.x = $dm.dmPositionX + [int]($dm.dmPelsWidth / 2)
    $pt.y = $dm.dmPositionY + [int]($dm.dmPelsHeight / 2)
    $hmon = [MonitorNative.Api]::MonitorFromPoint($pt, 2)
    if ($hmon -eq [IntPtr]::Zero) { return $null }
    $dx = 0; $dy = 0
    $hr = [MonitorNative.Api]::GetDpiForMonitor($hmon, 0, [ref]$dx, [ref]$dy)
    if ($hr -ne 0 -or $dx -le 0) { return $null }
    return [int][math]::Round($dx / 96 * 100)
  } catch { return $null }
}

function Get-MonitorIdentity([string]$MonitorDeviceId) {
  # Marca e modelo vêm do EDID (WmiMonitorID); o DeviceString do Windows
  # costuma trazer só o nome do conector.
  $brandMap = @{
    'SAM'='Samsung'; 'DEL'='Dell'; 'GSM'='LG'; 'ACR'='Acer'; 'AUS'='ASUS';
    'HWP'='HP'; 'HPN'='HP'; 'LEN'='Lenovo'; 'BNQ'='BenQ'; 'MSI'='MSI';
    'PHI'='Philips'; 'VSC'='ViewSonic'; 'GBT'='Gigabyte'; 'IVM'='iiyama';
    'SCE'='Sony'; 'APP'='Apple'; 'AAP'='Apple'; 'BOE'='BOE'; 'GIG'='Gigabyte'
  }
  $out = [pscustomobject]@{ brand = ''; model = ''; serial = '' }
  try {
    $ids = Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID -ErrorAction Stop
    $code = ''
    if ($MonitorDeviceId) {
      $parts = $MonitorDeviceId -split '\\'
      if ($parts.Count -gt 1) { $code = $parts[1] }
    }
    $sel = $null
    if ($code) { $sel = $ids | Where-Object { $_.InstanceName -like "*$code*" } | Select-Object -First 1 }
    if (-not $sel) { $sel = $ids | Select-Object -First 1 }

    $man = -join [char[]](@($sel.ManufacturerName) | Where-Object { $_ -ne 0 })
    $out.brand = if ($brandMap.ContainsKey($man)) { $brandMap[$man] } else { $man }
    $out.model = (-join [char[]](@($sel.UserFriendlyName) | Where-Object { $_ -ne 0 })).Trim()
    $out.serial = (-join [char[]](@($sel.SerialNumberID) | Where-Object { $_ -ne 0 })).Trim()
  } catch {}
  return $out
}

function Get-Monitors {
  $list = @()
  $i = 0
  while ($true) {
    $adapter = [MonitorNative.Api]::NewDevice()
    if (-not [MonitorNative.Api]::EnumDisplayDevices([NullString]::Value, [uint32]$i, [ref]$adapter, 0)) { break }
    $i++
    if (($adapter.StateFlags -band 0x1) -eq 0) { continue }   # DISPLAY_DEVICE_ACTIVE

    $cur = [MonitorNative.Api]::NewMode()
    if (-not [MonitorNative.Api]::EnumDisplaySettings($adapter.DeviceName, -1, [ref]$cur)) { continue }

    # Nome amigável do monitor (ex.: "Odyssey G93SC")
    $mon = [MonitorNative.Api]::NewDevice()
    $friendly = $adapter.DeviceString
    if ([MonitorNative.Api]::EnumDisplayDevices($adapter.DeviceName, 0, [ref]$mon, 0) -and $mon.DeviceString) {
      $friendly = $mon.DeviceString
    }
    $friendly = ($friendly -replace '_', ' ' -replace '\s*\((DP|HDMI|DVI|VGA)[^)]*\)\s*$', '').Trim()
    $identity = Get-MonitorIdentity $mon.DeviceID
    if ($identity.model) {
      $friendly = if ($identity.brand) { "$($identity.brand) $($identity.model)" } else { $identity.model }
    }

    # Modos disponíveis (agrupados por resolução, maior taxa de atualização)
    $modes = @{}
    $m = 0
    while ($true) {
      $dm = [MonitorNative.Api]::NewMode()
      if (-not [MonitorNative.Api]::EnumDisplaySettings($adapter.DeviceName, $m, [ref]$dm)) { break }
      $m++
      if ($dm.dmPelsWidth -lt 800 -or $dm.dmBitsPerPel -lt 32) { continue }
      $id = "{0}x{1}" -f $dm.dmPelsWidth, $dm.dmPelsHeight
      $hz = $dm.dmDisplayFrequency
      if ($hz -le 1) { continue }
      if (-not $modes.ContainsKey($id) -or $modes[$id] -lt $hz) { $modes[$id] = $hz }
    }

    $modeList = $modes.GetEnumerator() | ForEach-Object {
      $wh = $_.Key -split 'x'
      [pscustomobject]@{ width = [int]$wh[0]; height = [int]$wh[1]; hz = $_.Value }
    } | Sort-Object height, width

    $list += [pscustomobject]@{
      device   = $adapter.DeviceName
      name     = $friendly
      width    = $cur.dmPelsWidth
      height   = $cur.dmPelsHeight
      hz       = $cur.dmDisplayFrequency
      ppi      = (Get-Ppi $adapter.DeviceName $cur.dmPelsWidth)
      primary  = (($adapter.StateFlags -band 0x4) -ne 0)
      scale    = (Get-Scale $cur)
      modes    = @($modeList)
    }
  }
  return $list
}

function Set-Resolution([string]$Dev, [int]$W, [int]$H) {
  $target = $null
  $m = 0
  while ($true) {
    $dm = [MonitorNative.Api]::NewMode()
    if (-not [MonitorNative.Api]::EnumDisplaySettings($Dev, $m, [ref]$dm)) { break }
    $m++
    if ($dm.dmPelsWidth -eq $W -and $dm.dmPelsHeight -eq $H -and $dm.dmBitsPerPel -ge 32) {
      if (-not $target -or $dm.dmDisplayFrequency -gt $target.dmDisplayFrequency) { $target = $dm }
    }
  }
  if (-not $target) { return [pscustomobject]@{ ok = $false; error = 'modo não encontrado' } }

  # Usa o devmode exatamente como o driver enumerou (dmFields já preenchido).
  $flags = 0x1                                              # UPDATEREGISTRY
  $rc = [MonitorNative.Api]::ChangeDisplaySettingsEx($Dev, [ref]$target, [IntPtr]::Zero, $flags, [IntPtr]::Zero)
  $ok = ($rc -eq 0)
  return [pscustomobject]@{ ok = $ok; code = $rc }
}

function Set-TextSize([int]$Pct) {
  if ($Pct -lt 100) { $Pct = 100 }
  if ($Pct -gt 225) { $Pct = 225 }
  New-Item -Path 'HKCU:\Software\Microsoft\Accessibility' -Force | Out-Null
  Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Accessibility' -Name 'TextScaleFactor' -Value $Pct -Type DWord
  $res = [IntPtr]::Zero
  [void][MonitorNative.Api]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [IntPtr]::Zero, 'Accessibility', 0x2, 1000, [ref]$res)
  return [pscustomobject]@{ ok = $true; textScale = $Pct }
}

function Get-HdrState {
  try {
    $v = [MonitorNative.Hdr]::State()
    return [pscustomobject]@{
      supported = ($v[0] -eq 1)
      enabled   = ($v[1] -eq 1)
      bits      = $v[2]
    }
  } catch {
    return [pscustomobject]@{ supported = $false; enabled = $false; bits = 0 }
  }
}

function Set-Hdr([int]$Enable) {
  if ($Enable -ne 0 -and $Enable -ne 1) {
    return [pscustomobject]@{ ok = $false; error = 'on precisa ser 0 ou 1' }
  }
  $rc = [MonitorNative.Hdr]::Set($Enable -eq 1)
  $state = Get-HdrState
  return [pscustomobject]@{
    ok      = ($rc -eq 0)
    code    = $rc
    enabled = $state.enabled
    bits    = $state.bits
  }
}

switch ($Action) {
  'info' {
    $mons = Get-Monitors
    [pscustomobject]@{
      textScale = (Get-TextScale)
      hdr       = (Get-HdrState)
      monitors  = @($mons)
    } | ConvertTo-Json -Depth 6 -Compress
  }
  'setres' {
    (Set-Resolution $Device $Width $Height) | ConvertTo-Json -Compress
  }
  'textsize' {
    (Set-TextSize $Percent) | ConvertTo-Json -Compress
  }
  'sethdr' {
    (Set-Hdr $On) | ConvertTo-Json -Compress
  }
}
