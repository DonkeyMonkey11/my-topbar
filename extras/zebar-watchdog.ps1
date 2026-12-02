$log = "$env:USERPROFILE\scripts\zebar-watchdog.log"
if (-not (Get-Process -Name "zebar" -ErrorAction SilentlyContinue)) {
    Add-Content $log "$(Get-Date): Zebar NAO encontrado - reiniciando..."
    $shell = New-Object -ComObject "Shell.Application"
    $shell.ShellExecute("C:\Program Files\glzr.io\Zebar\zebar.exe", "", "", "open", 0)
} else {
    Add-Content $log "$(Get-Date): Zebar OK."
}
