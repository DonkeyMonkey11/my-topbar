# open-monitor.ps1 — abre o popup de monitor e o traz para a frente.
$ErrorActionPreference = 'SilentlyContinue'

& 'C:\Program Files\glzr.io\Zebar\zebar.exe' start-widget-preset --pack my-topbar --widget-name monitor-popup --preset default
Start-Sleep -Milliseconds 700
& (Join-Path $PSScriptRoot 'popup-front.ps1') -Title 'Zebar - my-topbar / monitor-popup'
