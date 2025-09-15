# demo.ps1 - Demostración completa (health, registro, login, reintentos, autorización)
$BASES = @("http://127.0.0.1:8888", "http://127.0.0.1:8080", "http://127.0.0.1:3001", "http://127.0.0.1:3002")
$BASE = $null

function Try-Base($url) {
  try {
    $r = Invoke-RestMethod "$url/health" -TimeoutSec 2
    return ($r -and $r.ok -eq $true)
  } catch { return $false }
}

foreach ($b in $BASES) {
  if (Try-Base $b) { $BASE = $b; break }
}
if (-not $BASE) {
  Write-Error "No pude contactar ninguna base (8888/8080/3001/3002). ¿Está todo levantado? Probar 'docker compose ps'."
  exit 1
}

function Get-Json($url, $headers=@{}, $method="GET", $body=$null) {
  try {
    if ($method -eq "GET") {
      return Invoke-RestMethod -Uri $url -Headers $headers -Method Get -TimeoutSec 5
    } elseif ($method -eq "POST") {
      return Invoke-RestMethod -Uri $url -Headers ($headers + @{"Content-Type"="application/json"}) -Method Post -Body ($body | ConvertTo-Json -Depth 5) -TimeoutSec 10
    } elseif ($method -eq "DELETE") {
      return Invoke-RestMethod -Uri $url -Headers $headers -Method Delete -TimeoutSec 5
    }
  } catch {
    Write-Warning $_.Exception.Message
    if ($_.ErrorDetails.Message) { Write-Host $_.ErrorDetails.Message }
    return $null
  }
}

Write-Host "Usando BASE: $BASE" -ForegroundColor Cyan

Write-Host "1) Health check via proxy/balanceador" -ForegroundColor Cyan
$r = Get-Json "$BASE/health"; $r | ConvertTo-Json
Write-Host "Repetir health para ver instancia alternando:" -ForegroundColor Yellow
1..4 | ForEach-Object {
  $r = Get-Json "$BASE/health"; $r | ConvertTo-Json; Start-Sleep -Milliseconds 300
}

Write-Host "`n2) Registrar usuario normal y admin" -ForegroundColor Cyan
# Ignorar si ya existen
$reg1 = Get-Json "$BASE/auth/register" -method "POST" -body @{ username="emilia"; password="1234"; role="user" }
if (-not $reg1) { Write-Host "(posible usuario ya existente)" -ForegroundColor DarkYellow }
$reg2 = Get-Json "$BASE/auth/register" -method "POST" -body @{ username="boss"; password="adminpass"; role="admin" }
if (-not $reg2) { Write-Host "(posible usuario ya existente)" -ForegroundColor DarkYellow }
($reg1 | ConvertTo-Json), ($reg2 | ConvertTo-Json) | Where-Object {$_}

Write-Host "`n3) Login user" -ForegroundColor Cyan
$userLogin = Get-Json "$BASE/auth/login" -method "POST" -body @{ username="emilia"; password="1234" }
if (-not $userLogin -or -not $userLogin.token) { Write-Error "Fallo login de usuario"; exit 1 }
$TOKEN_USER = $userLogin.token
Write-Host "TOKEN_USER: $TOKEN_USER"

Write-Host "`n4) POST /tasks -> reintentos al notifier (~50% falla)" -ForegroundColor Cyan
$task = Get-Json "$BASE/tasks" -method "POST" -headers @{ Authorization="Bearer $TOKEN_USER" } -body @{ title="Comprar harina" }
$task | ConvertTo-Json

Write-Host "`n5) GET /tasks" -ForegroundColor Cyan
Get-Json "$BASE/tasks" -headers @{ Authorization="Bearer $TOKEN_USER" } | ConvertTo-Json

Write-Host "`n6) Login admin y borrar una tarea (requiere rol admin)" -ForegroundColor Cyan
$adminLogin = Get-Json "$BASE/auth/login" -method "POST" -body @{ username="boss"; password="adminpass" }
if (-not $adminLogin -or -not $adminLogin.token) { Write-Error "Fallo login de admin"; exit 1 }
$TOKEN_ADMIN = $adminLogin.token
Write-Host "TOKEN_ADMIN: $TOKEN_ADMIN"

Write-Host "Listar tareas:" -ForegroundColor Yellow
$tasks = Get-Json "$BASE/tasks" -headers @{ Authorization="Bearer $TOKEN_ADMIN" }
$tasks | ConvertTo-Json

if ($tasks -and $tasks.tasks -and $tasks.tasks.Count -gt 0) {
  $firstId = $tasks.tasks[0].id
  Write-Host "Intentar DELETE /tasks/$firstId como admin:" -ForegroundColor Yellow
  Get-Json "$BASE/tasks/$firstId" -method "DELETE" -headers @{ Authorization="Bearer $TOKEN_ADMIN" } | ConvertTo-Json
} else {
  Write-Host "No hay tareas para borrar (ok para la demo si el notifier falló)."
}

Write-Host "`nPara probar failover: 'docker stop api1' y repetir /health" -ForegroundColor Green
