# Проверяет, что в папке проекта нет ключей подписи и паролей.
# Запуск: powershell -ExecutionPolicy Bypass -File scripts/check-secrets.ps1
# Код выхода 1 — найден ключ или пароль.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $root)) { $root = (Get-Location).Path }

$namePatterns = @('keystore\.properties$', '\.(p12|jks|keystore|pfx|pem|key|b64|age|enc)$')
$allowed = @('keystore\.properties\.example$', 'SECURITY\.md$', 'README\.md$', 'scripts[\\/]check-secrets\.(sh|ps1)$')
$textPatterns = @(
  'BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY',
  'storePassword=\S{3,}',
  'keyPassword=\S{3,}',
  'storePassword\s*=\s*"[^"]{3,}"',
  'keyPassword\s*=\s*"[^"]{3,}"',
  'Password:\s*\S{3,}'
)
$textExtensions = @('.js','.html','.css','.md','.kts','.properties','.yml','.yaml','.json','.txt','.xml','.gradle','.sh','.ps1','.example')

$fail = $false
$files = Get-ChildItem -Path $root -Recurse -File -Force | Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' -and $_.FullName -notmatch 'app[\\/]src[\\/]main[\\/]assets' }

foreach ($f in $files) {
  $rel = $f.FullName.Substring($root.Length).TrimStart('\', '/')
  $isAllowed = $false
  foreach ($a in $allowed) { if ($rel -match $a) { $isAllowed = $true; break } }

  $badName = $false
  foreach ($p in $namePatterns) { if ($rel -match $p) { $badName = $true; break } }
  if ($badName -and -not $isAllowed) {
    Write-Host "ОШИБКА: файл с ключом: $rel" -ForegroundColor Red
    $fail = $true
    continue
  }

  if ($isAllowed) { continue }
  if ($textExtensions -notcontains $f.Extension.ToLower()) { continue }

  try { $content = Get-Content -Path $f.FullName -Raw -Encoding UTF8 } catch { continue }
  if (-not $content) { continue }

  foreach ($p in $textPatterns) {
    if ($content -match $p) {
      Write-Host "ОШИБКА: в $rel найдены признаки ключа или пароля" -ForegroundColor Red
      $fail = $true
      break
    }
  }
}

if ($fail) {
  Write-Host ""
  Write-Host "Уберите ключи из папки проекта. Ключи храните вне репозитория (см. SECURITY.md)." -ForegroundColor Yellow
  exit 1
}

Write-Host "OK: ключей и паролей не найдено." -ForegroundColor Green
