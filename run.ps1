# run.ps1 - Levanta todo y valida que el proxy responda

function Wait-DockerRunning {
  $max = 20
  for ($i=0; $i -lt $max; $i++) {
    try { docker info | Out-Null; return $true } catch { Start-Sleep -Seconds 1 }
  }
  return $false
}

Write-Host "Verificando Docker Desktop..." -ForegroundColor Cyan
if (-not (Wait-DockerRunning)) {
  Write-Error "Docker no parece estar corriendo. Abrí Docker Desktop y probá de nuevo."
  exit 1
}

Write-Host "Build de imágenes (puede tardar la primera vez)..." -ForegroundColor Cyan
docker compose build

Write-Host "Levantando servicios..." -ForegroundColor Cyan
docker compose up -d

Write-Host "Esperando a que arranquen contenedores..." -ForegroundColor Yellow
Start-Sleep -Seconds 3

# Intentar health del proxy en 8888 (compose publica 8888:80)
$proxy = "http://127.0.0.1:8888/health"
$ok = $false
for ($i=0; $i -lt 10; $i++) {
  try {
    $r = Invoke-RestMethod $proxy -TimeoutSec 2
    if ($r.ok -eq $true) { $ok = $true; break }
  } catch { Start-Sleep -Seconds 1 }
}

if ($ok) {
  Write-Host "✅ Proxy OK en $proxy" -ForegroundColor Green
} else {
  Write-Warning "No se pudo contactar al proxy en $proxy aún. Probá de nuevo en unos segundos o ejecutá: 'docker compose logs -f nginx'"
}

Write-Host "Listo. Proxy en http://127.0.0.1:8888" -ForegroundColor Green
