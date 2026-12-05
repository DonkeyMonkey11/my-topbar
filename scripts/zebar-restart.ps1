# Reinicia o Zebar para recarregar a barra e os popups.
$ErrorActionPreference = 'SilentlyContinue'
$Root = Split-Path -Parent $PSScriptRoot

taskkill.exe /IM zebar.exe /F | Out-Null
Start-Sleep -Milliseconds 600
& wscript.exe (Join-Path $Root 'extras\start-zebar.vbs')
Start-Sleep -Milliseconds 1500
