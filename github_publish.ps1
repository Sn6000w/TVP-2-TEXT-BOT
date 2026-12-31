param(
  [ValidateSet("first", "release")]
  [string]$Mode = "first"
)

$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"
$appDir = [System.IO.Path]::GetFullPath($PSScriptRoot)
Set-Location $appDir

$defaultRepoUrl = "https://github.com/Sn6000w/TVP-2-TEXT-BOT.git"
$defaultSlug = "Sn6000w/TVP-2-TEXT-BOT"

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Write-Host "[BLAD] Nie znaleziono programu Git! Zainstaluj: https://git-scm.com/download/win" -ForegroundColor Red
  exit 1
}

Write-Host "==================================================================" -ForegroundColor Cyan
if ($Mode -eq "first") {
  Write-Host " PUBLIKACJA PROJEKTU NA GITHUB: $defaultSlug" -ForegroundColor Green
} else {
  Write-Host " WYDANIE NOWEJ WERSJI NA GITHUB RELEASES: $defaultSlug" -ForegroundColor Green
}
Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host ""

# 1. Skan bezpieczenstwa (klucze API i sekrety)
Write-Host "[1/4] Skanowanie bezpieczenstwa (wycieki kluczy API i sekretow)..." -ForegroundColor Cyan
$selfSkip = @("github_publish.ps1", "build-windows.yml", "Opublikuj_Na_GitHub.bat", "Wydaj_Nowa_Wersje_GitHub.bat")
$hits = Get-ChildItem -Recurse -File | Where-Object {
  $_.FullName -notmatch '\\(node_modules|dist|\.git)\\' -and ($selfSkip -notcontains $_.Name)
} | Select-String -Pattern '(AIza[0-9A-Za-z_\-]{20,}|BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY|ghp_[0-9A-Za-z]{30,})' -ErrorAction SilentlyContinue

if ($hits) {
  Write-Host "[STOP] WYKRYTO POTENCJALNY SEKRET / KLUCZ API W KODZIE:" -ForegroundColor Red
  $hits | ForEach-Object { Write-Host (" - " + $_.Path + ":" + $_.LineNumber) -ForegroundColor Yellow }
  exit 1
}
Write-Host "      [OK] Zero wyciekow kluczy API i sekretow!" -ForegroundColor Green

# 2. Adres repozytorium i wersja
$pkgPath = Join-Path $appDir "package.json"
$pkg = Get-Content $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
$curVer = [string]$pkg.version

if ($Mode -eq "first") {
  $inUrl = Read-Host ("Adres GitHub [Nacisnij ENTER aby uzyc: " + $defaultRepoUrl + "]")
  $repoUrl = if ([string]::IsNullOrWhiteSpace($inUrl)) { $defaultRepoUrl } else { $inUrl.Trim() }
  $newVer = $curVer
  $commitMsg = "Release v$newVer - TVP-2-TEXT-BOT Hardened MP4 + Centered PNG + Auto-Updater"
} else {
  Write-Host ("Obecna wersja w package.json: v" + $curVer) -ForegroundColor Yellow
  $inVer = Read-Host ("Podaj nowa wersje (np. 7.2.2 lub ENTER aby zostawic " + $curVer + ")")
  $newVer = if ([string]::IsNullOrWhiteSpace($inVer)) { $curVer } else { $inVer.Trim().TrimStart("v") }
  if ($newVer -notmatch '^\d+\.\d+\.\d+$') {
    Write-Host "[BLAD] Nieprawidlowy numer wersji! Uzyj formatu X.Y.Z (np. 7.2.2)." -ForegroundColor Red
    exit 1
  }
  $pkg.version = $newVer
  $pkg | ConvertTo-Json -Depth 10 | Set-Content $pkgPath -Encoding UTF8

  $inMsg = Read-Host "Krotki opis zmian (ENTER = domyslny)"
  $commitMsg = if ([string]::IsNullOrWhiteSpace($inMsg)) { "Release v$newVer - Aktualizacja TVP-2-TEXT-BOT" } else { $inMsg.Trim() }

  $existingOrigin = ""
  $tmpOrigin = & git remote get-url origin 2>$null
  if ($LASTEXITCODE -eq 0 -and $tmpOrigin) { $existingOrigin = ([string]$tmpOrigin).Trim() }
  $repoUrl = if ($existingOrigin) { $existingOrigin } else { $defaultRepoUrl }
}

$repoWebUrl = ($repoUrl -replace '\.git$', '').TrimEnd('/')

if ($repoUrl -match 'github\.com[:/]([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?)(?:\.git)?/?$') {
  $slug = $Matches[1]
  $pkg = Get-Content $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
  $pkg.githubRepo = $slug
  $pkg | ConvertTo-Json -Depth 10 | Set-Content $pkgPath -Encoding UTF8
  Write-Host ("      [OK] Auto-Updater ustawiony na: " + $slug) -ForegroundColor Green
}

# 3. Inicjalizacja Git + commit
Write-Host "[2/4] Przygotowanie lokalnego repozytorium Git..." -ForegroundColor Cyan
if (-not (Test-Path (Join-Path $appDir ".git"))) {
  & git init | Out-Null
  & git branch -M main 2>$null
}

$gName = (& git config user.name 2>$null)
if ([string]::IsNullOrWhiteSpace([string]$gName)) {
  $inName = Read-Host "Podaj swoja nazwe autora Git (np. Sn6000w)"
  if ([string]::IsNullOrWhiteSpace($inName)) { $inName = "Sn6000w" }
  & git config user.name $inName
}

$gEmail = (& git config user.email 2>$null)
if ([string]::IsNullOrWhiteSpace([string]$gEmail)) {
  $inMail = Read-Host "Podaj swoj adres email GitHub"
  if ([string]::IsNullOrWhiteSpace($inMail)) { $inMail = "sn6000w@users.noreply.github.com" }
  & git config user.email $inMail
}

$null = & git remote get-url origin 2>$null
if ($LASTEXITCODE -eq 0) {
  & git remote set-url origin $repoUrl
} else {
  & git remote add origin $repoUrl
}

Write-Host "[3/4] Zatwierdzanie plikow projektu (z .gitignore)..." -ForegroundColor Cyan
& git add -A
$statusOut = & git status --porcelain
if ($statusOut) {
  & git commit -m $commitMsg
  if ($LASTEXITCODE -ne 0) {
    Write-Host "[BLAD] git commit nie powiodl sie." -ForegroundColor Red
    exit 1
  }
} else {
  Write-Host "      [INFO] Brak nowych zmian lokalnych - wysylam obecny stan." -ForegroundColor Yellow
}

# 4. Wysylka na GitHub (z automatyczna obsluga bledu fetch first / non-empty repo!)
Write-Host "[4/4] Wysylanie na GitHub (origin main)..." -ForegroundColor Cyan
& git push -u origin main
$pushCode = $LASTEXITCODE

if ($pushCode -ne 0) {
  Write-Host ""
  Write-Host "[UWAGA] Repozytorium na GitHubie zawiera juz wczesniejsze pliki (np. stare README)." -ForegroundColor Yellow
  $ans = Read-Host "Zastapic stara zawartosc repozytorium ta gotowa wersja v$newVer? [T/n] (ENTER = TAK)"
  if ([string]::IsNullOrWhiteSpace($ans) -or $ans -match '^[tTyY]') {
    Write-Host "      Wysylam z --force (nadpisanie starej historii -> czysta wersja v$newVer)..." -ForegroundColor Cyan
    & git push -u origin main --force
    $pushCode = $LASTEXITCODE
  }
}

if ($pushCode -ne 0) {
  Write-Host "[BLAD] Nie udalo sie wyslac na GitHub. Sprawdz logowanie do konta GitHub." -ForegroundColor Red
  exit 1
}

Write-Host ""
Write-Host "==================================================================" -ForegroundColor Green
Write-Host " SUKCES! Kod v$newVer zostal opublikowany na GitHub!" -ForegroundColor Green
Write-Host " GitHub Actions automatycznie zbuduje i opublikuje za ~2-3 minuty:" -ForegroundColor Cyan
Write-Host "   - SylwesterTickerHunterPRO.exe" -ForegroundColor White
Write-Host "   - SylwesterTickerHunterPRO-v$newVer.zip (wszystkie pliki!)" -ForegroundColor White
Write-Host (" Sprawdz tutaj: " + $repoWebUrl + "/releases") -ForegroundColor Yellow
Write-Host "==================================================================" -ForegroundColor Green
