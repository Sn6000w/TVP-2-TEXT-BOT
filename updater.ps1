$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

$appDir = [System.IO.Path]::GetFullPath($PSScriptRoot)
$updateDir = Join-Path (Join-Path $env:USERPROFILE "Downloads") "TVP 2 Update"
if (-not (Test-Path $updateDir)) { New-Item -ItemType Directory -Path $updateDir -Force | Out-Null }

$pkgPath = Join-Path $appDir "package.json"
$savedRepo = "Sn6000w/TVP-2-TEXT-BOT"
$curVer = "1.1.0"
if (Test-Path $pkgPath) {
  try {
    $p = Get-Content $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($p.githubRepo -and ($p.githubRepo -match '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$')) { $savedRepo = $p.githubRepo.Trim() }
    if ($p.version) { $curVer = $p.version.Trim() }
  } catch {}
}

$allowedExts = @(".html", ".js", ".json", ".ps1", ".bat", ".md", ".txt", ".yml", ".yaml", ".css", "")
$allowedExact = @("LICENSE", ".gitignore")

$zips = @(Get-ChildItem -Path $updateDir -Filter "*.zip" -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
$zipToInstall = $null

if ($zips.Count -gt 0 -and $zips[0].Length -ge 2000) {
  Write-Host ("[1/2] Znaleziono lokalna paczke aktualizacji: " + $zips[0].Name) -ForegroundColor Green
  $zipToInstall = $zips[0].FullName
} else {
  Write-Host ("[1/2] Sprawdzam najnowsze wydanie na GitHub (" + $savedRepo + ")...") -ForegroundColor Cyan
  $hdr = @{ "User-Agent" = "TVP2-Text-Bot-Updater/1.1.0"; "Accept" = "application/vnd.github+json" }
  try {
    $rel = Invoke-RestMethod -Uri ("https://api.github.com/repos/" + $savedRepo + "/releases/latest") -Headers $hdr -TimeoutSec 12
  } catch {
    Write-Host ("[INFO] Brak jeszcze opublikowanego wydania Release na https://github.com/" + $savedRepo + "/releases") -ForegroundColor Yellow
    Write-Host "       Uruchom najpierw Opublikuj_Na_GitHub.bat, a za ~2 minuty GitHub sam zbuduje Release!" -ForegroundColor Gray
    exit 0
  }
  $tag = [string]$rel.tag_name
  Write-Host ("      Obecna wersja: v" + $curVer + " | Najnowsza na GitHub: " + $tag) -ForegroundColor Yellow

  $za = $rel.assets | Where-Object { $_.name -like "*.zip" } | Select-Object -First 1
  $dlUrl = if ($za) { [string]$za.browser_download_url } else { [string]$rel.zipball_url }
  if (-not $dlUrl) {
    Write-Host "[BLAD] Wydanie na GitHub nie zawiera pliku .zip." -ForegroundColor Red
    exit 1
  }

  $uri = [Uri]$dlUrl
  $okHosts = @("github.com", "api.github.com", "codeload.github.com", "objects.githubusercontent.com", "release-assets.githubusercontent.com")
  if ($uri.Scheme -ne "https" -or ($okHosts -notcontains $uri.Host)) {
    Write-Host "[BLAD] Odrzucono niedozwolony host pobierania!" -ForegroundColor Red
    exit 1
  }

  $safeTag = $tag -replace '[^A-Za-z0-9._-]', '_'
  $dlPath = Join-Path $updateDir ("GitHub_Update_" + $safeTag + ".zip")
  Write-Host ("      Pobieranie przez HTTPS: " + $dlUrl) -ForegroundColor Cyan
  Invoke-WebRequest -UseBasicParsing -Uri $dlUrl -Headers $hdr -OutFile $dlPath -TimeoutSec 35
  $zipToInstall = $dlPath
  $zips = @(Get-ChildItem -Path $updateDir -Filter "*.zip" -File -ErrorAction SilentlyContinue)
}

Write-Host "[2/2] Kontrola bezpieczenstwa (ZIP-Slip) i aktualizacja WSZYSTKICH plikow..." -ForegroundColor Cyan
$arc = [System.IO.Compression.ZipFile]::OpenRead($zipToInstall)
try {
  $entries = @()
  $totBytes = 0L
  foreach ($e in $arc.Entries) {
    if ([string]::IsNullOrEmpty($e.Name)) { continue }
    $n = $e.FullName.Replace("\", "/")
    if ($n.Contains("..") -or $n.StartsWith("/") -or ($n -match '^[A-Za-z]:')) {
      throw ("Wykryto niebezpieczna sciezke w ZIP (ZIP-Slip): " + $n)
    }
    $totBytes += $e.Length
    if ($totBytes -gt 35000000) {
      throw "Archiwum ZIP przekracza dozwolony limit 35 MB!"
    }
    $entries += @{ E = $e; N = $n }
  }

  $tops = @($entries | ForEach-Object {
    $ps = $_.N.Split("/")
    if ($ps.Length -gt 1) { $ps[0] } else { "" }
  } | Select-Object -Unique)
  $strip = if ($tops.Count -eq 1 -and $tops[0]) { $tops[0] + "/" } else { "" }

  $cnt = 0
  foreach ($item in $entries) {
    $rel = $item.N
    if ($strip -and $rel.StartsWith($strip)) { $rel = $rel.Substring($strip.Length) }
    if ([string]::IsNullOrWhiteSpace($rel)) { continue }
    if ($rel.StartsWith(".git/") -or $rel.StartsWith("node_modules/") -or $rel.StartsWith("dist/") -or $rel -match '(^|/)\.env') { continue }

    $leaf = [System.IO.Path]::GetFileName($rel)
    $ext = [System.IO.Path]::GetExtension($leaf).ToLower()
    if (($allowedExts -notcontains $ext) -and ($allowedExact -notcontains $leaf)) { continue }

    $dest = [System.IO.Path]::GetFullPath((Join-Path $appDir ($rel.Replace("/", "\"))))
    if (-not $dest.StartsWith($appDir, [System.StringComparison]::OrdinalIgnoreCase)) {
      throw "Odrzucono probe zapisu poza katalog aplikacji!"
    }
    $parent = [System.IO.Path]::GetDirectoryName($dest)
    if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }

    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($item.E, $dest, $true)
    $cnt++
  }
} finally {
  $arc.Dispose()
}

if ($savedRepo -and (Test-Path $pkgPath)) {
  try {
    $p2 = Get-Content $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $p2.githubRepo) {
      $p2.githubRepo = $savedRepo
      $p2 | ConvertTo-Json -Depth 10 | Set-Content $pkgPath -Encoding UTF8
    }
  } catch {}
}

foreach ($z in $zips) { Remove-Item -Path $z.FullName -Force -ErrorAction SilentlyContinue }
$leg = Join-Path $updateDir "_Zainstalowane"
if (Test-Path $leg) { Remove-Item -Path $leg -Recurse -Force -ErrorAction SilentlyContinue }

Write-Host ""
Write-Host ("==================================================================") -ForegroundColor Green
Write-Host (" [SUKCES] Zaktualizowano " + $cnt + " plikow (README, kod, .bat, workflows)!") -ForegroundColor Green
Write-Host ("          Stare pliki .zip zostaly automatycznie usuniete.") -ForegroundColor Green
Write-Host ("==================================================================") -ForegroundColor Green
