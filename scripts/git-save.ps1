# Salva as mudanças da barra no GitHub.
# Uso: rode este script dentro da pasta my-topbar (ou dê duplo clique).
$ErrorActionPreference = 'Stop'

$repo = "C:\Users\Rodrigo\.glzr\zebar\my-topbar"
Set-Location $repo

# Mensagem de commit opcional (1º argumento) ou padrão com data/hora.
$msg = if ($args.Count -gt 0) { $args -join ' ' } else { "Atualizacao $(Get-Date -Format 'yyyy-MM-dd HH:mm')" }

git add -A
git commit -m $msg
git push

Write-Host "`nPronto! Barra salva no GitHub." -ForegroundColor Green
