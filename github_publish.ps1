param(
  [ValidateSet("first", "release")]
  [string]$Mode = "first"
)

$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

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

# 0. Sprawdz czy istnieje plik workflow GitHub Actions
$wfPath = Join-Path $appDir ".github\workflows\build-windows.yml"
if (-not (Test-Path $wfPath)) {
  Write-Host "[BLAD] Brak pliku .github\workflows\build-windows.yml - bez niego GitHub nie utworzy Release!" -ForegroundColor Red
  exit 1
}

# 1. Skan bezpieczenstwa (klucze API i sekrety)
Write-Host "[1/5] Skanowanie bezpieczenstwa (wycieki kluczy API i sekretow)..." -ForegroundColor Cyan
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
  $commitMsg = "Release v$newVer - TVP-2-TEXT-BOT Auto-Release ZIP + EXE"
} else {
  Write-Host ("Obecna wersja w package.json: v" + $curVer) -ForegroundColor Yellow
  $inVer = Read-Host ("Podaj nowa wersje (np. 1.2.0 lub ENTER aby zostawic " + $curVer + ")")
  $newVer = if ([string]::IsNullOrWhiteSpace($inVer)) { $curVer } else { $inVer.Trim().TrimStart("v") }
  if ($newVer -notmatch '^\d+\.\d+\.\d+$') {
    Write-Host "[BLAD] Nieprawidlowy numer wersji! Uzyj formatu X.Y.Z (np. 1.2.0)." -ForegroundColor Red
    exit 1
  }
  $pkg.version = $newVer
  $pkg | ConvertTo-Json -Depth 10 | Set-Content $pkgPath -Encoding UTF8
  $idxHtmlPath = Join-Path $appDir "app\index.html"
  if (Test-Path $idxHtmlPath) {
    $idxTxt = [System.IO.File]::ReadAllText($idxHtmlPath, [System.Text.Encoding]::UTF8)
    $idxTxt = $idxTxt -replace "const APP_VERSION = '[^']+';", ("const APP_VERSION = '" + $newVer + "';")
    $idxTxt = $idxTxt -replace 'PRO v\d+\.\d+(?:\.\d+)?', ("PRO v" + $newVer)
    [System.IO.File]::WriteAllText($idxHtmlPath, $idxTxt, (New-Object System.Text.UTF8Encoding($false)))
  }

  $inMsg = Read-Host "Krotki opis zmian (ENTER = domyslny)"
  $commitMsg = if ([string]::IsNullOrWhiteSpace($inMsg)) { "Release v$newVer - Aktualizacja TVP-2-TEXT-BOT" } else { $inMsg.Trim() }

  $existingOrigin = ""
  $tmpOrigin = & git remote get-url origin 2>$null
  if ($LASTEXITCODE -eq 0 -and $tmpOrigin) { $existingOrigin = ([string]$tmpOrigin).Trim() }
  $repoUrl = if ($existingOrigin) { $existingOrigin } else { $defaultRepoUrl }
}

$repoWebUrl = ($repoUrl -replace '\.git$', '').TrimEnd('/')
$slug = $defaultSlug
if ($repoUrl -match 'github\.com[:/]([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?)(?:\.git)?/?$') {
  $slug = $Matches[1]
  $pkg = Get-Content $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
  $pkg.githubRepo = $slug
  $pkg | ConvertTo-Json -Depth 10 | Set-Content $pkgPath -Encoding UTF8
  Write-Host ("      [OK] Auto-Updater ustawiony na: " + $slug) -ForegroundColor Green
}

# 3. Inicjalizacja Git + commit
Write-Host "[2/5] Przygotowanie lokalnego repozytorium Git..." -ForegroundColor Cyan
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

Write-Host "[3/5] Zatwierdzanie plikow projektu (lacznie z .github/workflows/build-windows.yml)..." -ForegroundColor Cyan
& git add -A
& git add -f .github/workflows/build-windows.yml 2>$null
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

# 4. Wysylka na GitHub (main)
Write-Host "[4/5] Wysylanie na GitHub (origin main)..." -ForegroundColor Cyan
& git push -u origin main
$pushCode = $LASTEXITCODE

if ($pushCode -ne 0) {
  Write-Host ""
  Write-Host "[UWAGA] Repozytorium na GitHubie zawiera juz wczesniejsze pliki." -ForegroundColor Yellow
  $ans = Read-Host "Zastapic stara zawartosc repozytorium ta gotowa wersja v$newVer? [T/n] (ENTER = TAK)"
  if ([string]::IsNullOrWhiteSpace($ans) -or $ans -match '^[tTyY]') {
    Write-Host "      Wysylam z --force (czysta wersja v$newVer)..." -ForegroundColor Cyan
    & git push -u origin main --force
    $pushCode = $LASTEXITCODE
  }
}

if ($pushCode -ne 0) {
  Write-Host ""
  Write-Host "[BLAD] Push nie powiodl sie!" -ForegroundColor Red
  Write-Host "UWAGA: Jesli komunikat powyzej mowil 'refusing to allow ... without workflow permission':" -ForegroundColor Yellow
  Write-Host "  Twoj token/logowanie Git nie ma uprawnienia 'workflow'." -ForegroundColor Yellow
  Write-Host "  Zaloguj sie ponownie w przegladarce (git credential-manager) lub dodaj zakres 'workflow' do tokena!" -ForegroundColor Yellow
  exit 1
}

# 5. Live weryfikacja GitHub Actions i Releases (czekamy az Etap 1 utworzy Release z .ZIP!)
Write-Host ""
Write-Host "[5/5] Sprawdzam na zywo status GitHub Actions i Releases dla v$newVer..." -ForegroundColor Cyan
$hdr = @{ "User-Agent" = "TVP2-Text-Bot-Publisher/1.1.5"; "Accept" = "application/vnd.github+json" }
$relFound = $false
$lastRunUrl = "$repoWebUrl/actions"

for ($try = 1; $try -le 12; $try++) {
  Start-Sleep -Seconds 5
  try {
    $runs = Invoke-RestMethod -Uri ("https://api.github.com/repos/" + $slug + "/actions/runs?per_page=1") -Headers $hdr -TimeoutSec 8
    if ($runs.workflow_runs -and $runs.workflow_runs.Count -gt 0) {
      $r = $runs.workflow_runs[0]
      $lastRunUrl = [string]$r.html_url
      $st = [string]$r.status
      $conc = [string]$r.conclusion
      Write-Host ("      [" + ($try * 5) + "s] GitHub Actions: status=" + $st + $(if ($conc) { ", wynik=" + $conc } else { "" })) -ForegroundColor Gray
      if ($conc -eq "failure") {
        Write-Host ""
        Write-Host "[UWAGA] Workflow zglosil blad! Otworz log bledu tutaj:" -ForegroundColor Red
        Write-Host ("        " + $lastRunUrl) -ForegroundColor Yellow
        break
      }
    }
  } catch {}

  try {
    $rel = Invoke-RestMethod -Uri ("https://api.github.com/repos/" + $slug + "/releases/tags/v" + $newVer) -Headers $hdr -TimeoutSec 8
    if ($rel -and $rel.tag_name) {
      $relFound = $true
      $assetNames = @($rel.assets | ForEach-Object { $_.name }) -join ", "
      Write-Host ""
      Write-Host "==================================================================" -ForegroundColor Green
      Write-Host (" SUKCES 100%! WYDANIE " + $rel.tag_name + " JEST JUZ W GITHUB RELEASES!") -ForegroundColor Green
      Write-Host (" Pliki w Release teraz: " + $assetNames) -ForegroundColor White
      Write-Host " (Plik SylwesterTickerHunterPRO.exe dolaczy automatycznie za ~2 min!)" -ForegroundColor Cyan
      Write-Host (" Link: " + $rel.html_url) -ForegroundColor Yellow
      Write-Host "==================================================================" -ForegroundColor Green
      break
    }
  } catch {}
}

if (-not $relFound) {
  Write-Host ""
  Write-Host "==================================================================" -ForegroundColor Yellow
  Write-Host " Kod zostal wyslany na GitHub! Sprawdz postep budowania tutaj:" -ForegroundColor Yellow
  Write-Host ("   Actions:  " + $lastRunUrl) -ForegroundColor White
  Write-Host ("   Releases: " + $repoWebUrl + "/releases") -ForegroundColor White
  Write-Host " Jesli zakladka Actions jest pusta -> wlacz Actions w Settings -> Actions -> General" -ForegroundColor Gray
  Write-Host " i ustaw Workflow permissions na 'Read and write permissions'." -ForegroundColor Gray
  Write-Host "==================================================================" -ForegroundColor Yellow
}
