param(
  [int]$StartPort = 8765,
  [string]$RootDir = (Join-Path $PSScriptRoot "app")
)

Add-Type -AssemblyName System.IO.Compression.FileSystem
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$appBaseDir = [System.IO.Path]::GetFullPath($PSScriptRoot)
$appBasePrefix = $appBaseDir.TrimEnd('\') + '\'
$rootFull = [System.IO.Path]::GetFullPath($RootDir)
$rootFullPrefix = $rootFull.TrimEnd('\') + '\'
$downloadsDir = Join-Path $env:USERPROFILE "Downloads"
$videosDir = Join-Path (Join-Path $env:USERPROFILE "Videos") "SylwesterTickerHunter"
$updateDir = Join-Path $downloadsDir "TVP 2 #1 - Updates"
$faviconPath = Join-Path (Join-Path $appBaseDir "assets") "tvp2_bot.ico"
if (-not (Test-Path $videosDir)) { New-Item -ItemType Directory -Path $videosDir -Force | Out-Null }

function Write-Utf8NoBom([string]$FilePath, [string]$Text) {
  [System.IO.File]::WriteAllText($FilePath, $Text, (New-Object System.Text.UTF8Encoding($false)))
}

function Copy-StreamWithLimit($InStream, $OutStream, [long]$MaxBytes) {
  $buf = New-Object byte[] 65536
  $total = 0L
  while ($true) {
    $read = $InStream.Read($buf, 0, $buf.Length)
    if ($read -le 0) { break }
    $total += $read
    if ($total -gt $MaxBytes) {
      throw "Przekroczono maksymalny dozwolony rozmiar przesylanych danych."
    }
    $OutStream.Write($buf, 0, $read)
  }
  return $total
}

# Kryptograficzny token sesyjny CSRF/Auth
$rngBytes = New-Object byte[] 24
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($rngBytes)
$script:SessionToken = [Convert]::ToBase64String($rngBytes).Replace("+", "-").Replace("/", "_").TrimEnd("=")

$script:ProcessedZips = New-Object 'System.Collections.Generic.HashSet[string]'
$script:ApiHitTimes = New-Object 'System.Collections.Generic.Queue[long]'
$script:RepoSlugRegex = '^[A-Za-z0-9_.-]{1,100}/[A-Za-z0-9_.-]{1,100}$'
$script:AllowedUpdateExts = @(".html", ".js", ".json", ".ps1", ".bat", ".md", ".txt", ".yml", ".yaml", ".css", ".png", ".ico")
$script:AllowedExactNames = @("LICENSE", ".gitignore")

function Find-FfmpegExe {
  $candidates = @(
    (Join-Path $appBaseDir "node_modules\ffmpeg-static\ffmpeg.exe"),
    (Join-Path $appBaseDir "ffmpeg.exe")
  )
  foreach ($c in $candidates) {
    if (Test-Path $c -PathType Leaf) { return $c }
  }
  $cmd = Get-Command ffmpeg.exe -ErrorAction SilentlyContinue
  if ($cmd -and $cmd.Source) { return $cmd.Source }
  return $null
}

$script:FfmpegPath = Find-FfmpegExe

function Test-RateLimit {
  $nowMs = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
  while ($script:ApiHitTimes.Count -gt 0 -and ($nowMs - $script:ApiHitTimes.Peek()) -gt 10000) {
    $null = $script:ApiHitTimes.Dequeue()
  }
  if ($script:ApiHitTimes.Count -ge 45) { return $false }
  $script:ApiHitTimes.Enqueue($nowMs)
  return $true
}

function Add-SecurityHeaders($ctx, [bool]$IsHtml = $false) {
  $ctx.Response.Headers.Set("X-Content-Type-Options", "nosniff")
  $ctx.Response.Headers.Set("X-Frame-Options", "DENY")
  $ctx.Response.Headers.Set("Referrer-Policy", "no-referrer")
  $ctx.Response.Headers.Set("Cross-Origin-Resource-Policy", "same-origin")
  $ctx.Response.Headers.Set("Permissions-Policy", "camera=(), microphone=(), geolocation=(), payment=()")
  $ctx.Response.Headers.Set("Cache-Control", "no-store")
  if ($IsHtml) {
    $csp = "default-src 'self'; script-src 'self' 'unsafe-inline' 'wasm-unsafe-eval' https://cdn.jsdelivr.net blob:; worker-src 'self' blob:; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; media-src 'self' blob:; connect-src 'self' https://generativelanguage.googleapis.com https://cdn.jsdelivr.net https://api.github.com; object-src 'none'; base-uri 'self'; frame-ancestors 'none'"
    $ctx.Response.Headers.Set("Content-Security-Policy", $csp)
  }
}

function Remove-FileWithRetry([string]$FilePath, [int]$Retries = 3) {
  for ($i = 0; $i -lt $Retries; $i++) {
    if (-not (Test-Path $FilePath)) { return $true }
    try {
      Remove-Item -Path $FilePath -Force -ErrorAction Stop
      return $true
    } catch {
      Start-Sleep -Milliseconds 250
    }
  }
  return $false
}

function Remove-LegacyInstalledFolder {
  $legacyDir = Join-Path $updateDir "_Zainstalowane"
  if (Test-Path $legacyDir) {
    Remove-Item -Path $legacyDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}

function Sanitize-BaseName([string]$Name) {
  $base = if ($Name) { $Name } else { "pozdrowienie" }
  $base = $base -replace '\.(mp4|webm|png)$', ''
  $base = $base -replace '[<>:"/\\|?*\x00-\x1F]+', '_'
  $base = $base.Trim().TrimEnd('.')
  if ([string]::IsNullOrWhiteSpace($base) -or ($base -match '^(con|prn|aux|nul|com[1-9]|lpt[1-9])$')) {
    $base = "nagranie_" + [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
  }
  if ($base.Length -gt 120) { $base = $base.Substring(0, 120) }
  return $base
}

function Get-ConfiguredGithubRepo {
  $pkgPath = Join-Path $appBaseDir "package.json"
  if (Test-Path $pkgPath) {
    try {
      $pkg = Get-Content -Path $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
      if ($pkg.githubRepo -and ($pkg.githubRepo -match $script:RepoSlugRegex)) {
        return $pkg.githubRepo.Trim()
      }
    } catch {}
  }
  return "Sn6000w/TVP-2-TEXT-BOT"
}

function Set-ConfiguredGithubRepo([string]$RepoSlug) {
  $clean = if ($RepoSlug) { $RepoSlug.Trim() } else { "" }
  if ($clean -and -not ($clean -match $script:RepoSlugRegex)) {
    return @{ ok = $false; error = "Nieprawidlowy format repozytorium (uzyj: uzytkownik/nazwa-repo)." }
  }
  $pkgPath = Join-Path $appBaseDir "package.json"
  if (Test-Path $pkgPath) {
    $pkg = Get-Content -Path $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($pkg.PSObject.Properties.Name -contains "githubRepo") {
      $pkg.githubRepo = $clean
    } else {
      $pkg | Add-Member -NotePropertyName "githubRepo" -NotePropertyValue $clean
    }
    Write-Utf8NoBom $pkgPath ($pkg | ConvertTo-Json -Depth 10)
  }
  return @{ ok = $true; repo = $clean }
}

function Get-CurrentAppVersion {
  $pkgPath = Join-Path $appBaseDir "package.json"
  if (Test-Path $pkgPath) {
    try {
      $pkg = Get-Content -Path $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
      if ($pkg.version -and ($pkg.version -match '^\d+\.\d+(?:\.\d+)?$')) { return $pkg.version.Trim() }
    } catch {}
  }
  $idxPath = Join-Path $rootFull "index.html"
  if (Test-Path $idxPath) {
    try {
      $head = (Get-Content -Path $idxPath -TotalCount 20 -Encoding UTF8) -join "`n"
      if ($head -match 'PRO\s+v(\d+\.\d+(?:\.\d+)?)') { return $Matches[1] }
    } catch {}
  }
  return "1.3.5"
}

function Compare-SemVer([string]$A, [string]$B) {
  $pa = @(0, 0, 0); $pb = @(0, 0, 0)
  if ($A -match '(\d+)\.(\d+)(?:\.(\d+))?') { $pa = @([int]$Matches[1], [int]$Matches[2], $(if ($Matches[3]) { [int]$Matches[3] } else { 0 })) }
  if ($B -match '(\d+)\.(\d+)(?:\.(\d+))?') { $pb = @([int]$Matches[1], [int]$Matches[2], $(if ($Matches[3]) { [int]$Matches[3] } else { 0 })) }
  for ($i = 0; $i -lt 3; $i++) {
    if ($pa[$i] -ne $pb[$i]) { return $pa[$i] - $pb[$i] }
  }
  return 0
}

# Automatyczny Auto-Updater (ZIP-Slip-safe): zero dodatkowych podfolderow, aktualizuje tylko gdy wersja ZIP > obecna
function Invoke-ZipAutoUpdate([string]$ZipPathOverride = "") {
  $zips = @()
  $newest = $null
  $newestSig = ""
  if ($ZipPathOverride) {
    if (-not (Test-Path $ZipPathOverride -PathType Leaf)) { return @{ updated = $false } }
    $newest = Get-Item $ZipPathOverride
    $newestSig = "override|$($newest.Length)|$($newest.LastWriteTimeUtc.Ticks)"
  } else {
    if (-not (Test-Path $updateDir)) { return @{ updated = $false } }
    $zips = @(Get-ChildItem -Path $updateDir -Filter "*.zip" -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
    if ($zips.Count -eq 0) { return @{ updated = $false } }

    $freshZips = @()
    foreach ($z in $zips) {
      $sig = "$($z.Name)|$($z.Length)|$($z.LastWriteTimeUtc.Ticks)"
      if (-not $script:ProcessedZips.Contains($sig) -and $z.Length -ge 2000 -and $z.Length -le 26214400) {
        $freshZips += @{ File = $z; Sig = $sig }
      }
    }
    if ($freshZips.Count -eq 0) { return @{ updated = $false } }

    $newest = $freshZips[0].File
    $newestSig = $freshZips[0].Sig
    $sz1 = $newest.Length
    Start-Sleep -Milliseconds 350
    $newest.Refresh()
    if ($newest.Length -ne $sz1) { return @{ updated = $false; pending = $true } }
  }

  $curVerNow = Get-CurrentAppVersion
  $savedRepoBefore = Get-ConfiguredGithubRepo
  $zipArc = $null
  try {
    $zipArc = [System.IO.Compression.ZipFile]::OpenRead($newest.FullName)
    $totalBytes = 0L
    $hasValidIndex = $false
    $zipVer = ""
    $fileEntries = @()

    foreach ($entry in $zipArc.Entries) {
      if ([string]::IsNullOrEmpty($entry.Name)) { continue }
      $norm = $entry.FullName.Replace("\", "/")
      $segs = $norm.Split("/")
      if ($norm.Contains([char]0) -or ($segs -contains "..") -or $norm.StartsWith("/") -or ($norm -match '^[A-Za-z]:')) {
        throw "Odrzucono niebezpieczna sciezke w ZIP (ochrona ZIP-Slip)."
      }
      $totalBytes += $entry.Length
      if ($totalBytes -gt 35000000) {
        throw "Archiwum ZIP przekracza limit bezpieczenstwa 35 MB."
      }
      if ($entry.Name -ieq "index.html" -and $entry.Length -ge 2000) {
        $sr = New-Object System.IO.StreamReader($entry.Open(), [System.Text.Encoding]::UTF8)
        try { $sampleHtml = $sr.ReadToEnd() } finally { $sr.Close() }
        if ($sampleHtml -match 'Sylwester Ticker Hunter' -or $sampleHtml -match 'sth-csrf') {
          $hasValidIndex = $true
          if (-not $zipVer -and $sampleHtml -match 'PRO\s+v(\d+\.\d+(?:\.\d+)?)') { $zipVer = $Matches[1] }
        }
      }
      if (($entry.Name -ieq "version.json" -or $entry.Name -ieq "package.json") -and $entry.Length -lt 65536 -and -not $zipVer) {
        $srV = New-Object System.IO.StreamReader($entry.Open(), [System.Text.Encoding]::UTF8)
        try {
          $jo = ($srV.ReadToEnd() -replace "^\uFEFF", "") | ConvertFrom-Json
          if ($jo.version -and ([string]$jo.version -match '^\d+\.\d+(?:\.\d+)?$')) { $zipVer = [string]$jo.version }
        } catch {} finally { $srV.Close() }
      }
      $fileEntries += @{ Entry = $entry; Norm = $norm }
    }

    if (-not $hasValidIndex) {
      $null = $script:ProcessedZips.Add($newestSig)
      return @{ updated = $false; error = "Brak prawidlowego index.html w paczce ZIP." }
    }

    if ($zipVer -and ((Compare-SemVer $zipVer $curVerNow) -le 0)) {
      $null = $script:ProcessedZips.Add($newestSig)
      return @{ updated = $false; skippedOlder = $true; version = $zipVer }
    }

    # Wykryj wspolny folder glowny w ZIP i rozpakuj bezposrednio do katalogu aplikacji (bez dodatkowych podfolderow)
    $topFolders = @($fileEntries | ForEach-Object {
      $parts = $_.Norm.Split("/")
      if ($parts.Length -gt 1) { $parts[0] } else { "" }
    } | Select-Object -Unique)
    $stripPrefix = if ($topFolders.Count -eq 1 -and -not [string]::IsNullOrEmpty($topFolders[0])) { $topFolders[0] + "/" } else { "" }

    $updatedFilesCount = 0
    foreach ($fe in $fileEntries) {
      $rel = $fe.Norm
      if ($stripPrefix -and $rel.StartsWith($stripPrefix)) {
        $rel = $rel.Substring($stripPrefix.Length)
      }
      if ([string]::IsNullOrWhiteSpace($rel)) { continue }
      if ($rel.StartsWith(".git/") -or $rel.StartsWith("node_modules/") -or $rel.StartsWith("dist/") -or $rel -match '(^|/)\.env') { continue }

      $leaf = [System.IO.Path]::GetFileName($rel)
      $ext = [System.IO.Path]::GetExtension($leaf).ToLower()
      if (($script:AllowedUpdateExts -notcontains $ext) -and ($script:AllowedExactNames -notcontains $leaf)) { continue }

      $destPath = [System.IO.Path]::GetFullPath((Join-Path $appBaseDir ($rel.Replace("/", "\"))))
      if (-not $destPath.StartsWith($appBasePrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Odrzucono wyjscie poza katalog aplikacji (ZIP-Slip)."
      }
      $destParent = [System.IO.Path]::GetDirectoryName($destPath)
      if (-not (Test-Path $destParent)) { New-Item -ItemType Directory -Path $destParent -Force | Out-Null }

      try {
        [System.IO.Compression.ZipFileExtensions]::ExtractToFile($fe.Entry, $destPath, $true)
        $updatedFilesCount++
      } catch {}
    }

    $zipArc.Dispose()
    $zipArc = $null

    if ($savedRepoBefore -and -not (Get-ConfiguredGithubRepo)) {
      $null = Set-ConfiguredGithubRepo $savedRepoBefore
    }

    if ($updatedFilesCount -le 0) {
      $null = $script:ProcessedZips.Add($newestSig)
      return @{ updated = $false; error = "Zaden plik z paczki ZIP nie zostal zaktualizowany." }
    }

    $deletedCount = 0
    if (-not $ZipPathOverride) {
      foreach ($z in $zips) {
        $sig = "$($z.Name)|$($z.Length)|$($z.LastWriteTimeUtc.Ticks)"
        $null = $script:ProcessedZips.Add($sig)
        if (Remove-FileWithRetry $z.FullName 3) { $deletedCount++ }
      }
    }

    Write-Host "[AUTO-UPDATE] Zaktualizowano $updatedFilesCount plikow z $($newest.Name) (v$zipVer)." -ForegroundColor Green
    return @{ updated = $true; file = $newest.Name; version = $zipVer; filesUpdated = $updatedFilesCount; cleaned = $deletedCount }
  } catch {
    if ($zipArc) { try { $zipArc.Dispose() } catch {} }
    $null = $script:ProcessedZips.Add($newestSig)
    Write-Host "[AUTO-UPDATE BLAD] $($_.Exception.Message)" -ForegroundColor Red
    return @{ updated = $false; error = "Nie udalo sie zainstalowac paczki ZIP." }
  }
}

function Invoke-GithubReleaseCheck([string]$RepoOverride) {
  $repo = if ($RepoOverride -and ($RepoOverride.Trim() -match $script:RepoSlugRegex)) { $RepoOverride.Trim() } else { Get-ConfiguredGithubRepo }
  $curVer = Get-CurrentAppVersion
  if (-not $repo) { return @{ ok = $false; unconfigured = $true; currentVersion = $curVer } }

  try {
    $headers = @{ "User-Agent" = "SylwesterTickerHunterPRO-Updater/$curVer"; "Accept" = "application/vnd.github+json" }
    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers -TimeoutSec 8
    $tag = [string]$rel.tag_name
    $hasUpdate = (Compare-SemVer $tag $curVer) -gt 0
    $zipUrl = ""
    if ($rel.assets) {
      $za = $rel.assets | Where-Object { $_.name -like "*.zip" } | Select-Object -First 1
      if ($za) { $zipUrl = [string]$za.browser_download_url }
    }
    if (-not $zipUrl -and $rel.zipball_url) { $zipUrl = [string]$rel.zipball_url }
    return @{
      ok = $true; repo = $repo; currentVersion = $curVer; latestTag = $tag
      hasUpdate = $hasUpdate; zipUrl = $zipUrl; htmlUrl = [string]$rel.html_url
    }
  } catch {
    return @{ ok = $false; error = "Nie udalo sie sprawdzic wydan na GitHub." }
  }
}

function Invoke-GithubReleaseInstall([string]$RepoOverride) {
  $info = Invoke-GithubReleaseCheck $RepoOverride
  if (-not $info.ok) { return $info }
  if (-not $info.hasUpdate) { return @{ ok = $true; updated = $false; skippedOlder = $true; latestTag = $info.latestTag } }
  if (-not $info.zipUrl) { return @{ ok = $false; error = "Wydanie na GitHub nie posiada pliku .zip." } }

  $dlPath = $null
  $dlPart = $null
  try {
    $uri = [Uri]$info.zipUrl
    $allowedHosts = @("github.com", "api.github.com", "codeload.github.com", "objects.githubusercontent.com", "release-assets.githubusercontent.com")
    if ($uri.Scheme -ne "https" -or ($allowedHosts -notcontains $uri.Host)) {
      return @{ ok = $false; error = "Odrzucono niedozwolony adres pobierania." }
    }
    $dlPath = Join-Path ([System.IO.Path]::GetTempPath()) ("tvp1_gh_" + [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() + ".zip")
    $dlPart = "$dlPath.part"
    $headers = @{ "User-Agent" = "SylwesterTickerHunterPRO-Updater/$($info.currentVersion)" }
    $ProgressPreference = 'SilentlyContinue'
    if (Test-Path $dlPart) { Remove-Item -Path $dlPart -Force -ErrorAction SilentlyContinue }
    Invoke-WebRequest -UseBasicParsing -Uri $info.zipUrl -Headers $headers -OutFile $dlPart -TimeoutSec 25
    Move-Item -Path $dlPart -Destination $dlPath -Force
    $res = Invoke-ZipAutoUpdate $dlPath
    return @{ ok = [bool]($res.updated -or $res.skippedOlder); updated = [bool]$res.updated; file = $res.file; filesUpdated = $res.filesUpdated; latestTag = $info.latestTag; error = $res.error }
  } catch {
    return @{ ok = $false; error = "Blad pobierania aktualizacji z GitHub." }
  } finally {
    if ($dlPart -and (Test-Path $dlPart)) { Remove-Item -Path $dlPart -Force -ErrorAction SilentlyContinue }
    if ($dlPath -and (Test-Path $dlPath)) { Remove-Item -Path $dlPath -Force -ErrorAction SilentlyContinue }
  }
}

# Zapis wideo MP4 (konwertuje WebM -> prawdziwe H.264/AAC .mp4 przez ffmpeg jesli dostepny + przycina -5s!)
function Invoke-SaveVideoMp4($ctx) {
  $rawName = $ctx.Request.Headers["X-STH-Filename"]
  $isNativeMp4 = ($ctx.Request.Headers["X-STH-Native-Mp4"] -eq "1")
  $trimStr = $ctx.Request.Headers["X-STH-Trim-Sec"]
  $trimVal = 0.0
  if ($trimStr) { [double]::TryParse($trimStr, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$trimVal) | Out-Null }

  $safeBase = Sanitize-BaseName $rawName
  $finalMp4 = Join-Path $videosDir ($safeBase + ".mp4")
  $rawExt = if ($isNativeMp4) { ".mp4" } else { ".webm" }

  if ($ctx.Request.ContentLength64 -gt 629145600) {
    return @{ ok = $false; error = "Plik wideo przekracza limit bezpieczenstwa 600 MB." }
  }
  if (-not (Test-Path $videosDir)) { New-Item -ItemType Directory -Path $videosDir -Force | Out-Null }
  $tmpPath = Join-Path $videosDir ("_tmp_" + [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() + "_" + $safeBase + $rawExt)

  $fileLen = 0L
  $fs = [System.IO.File]::Create($tmpPath)
  try {
    $fileLen = Copy-StreamWithLimit $ctx.Request.InputStream $fs 629145600
  } catch {
    $fs.Close()
    Remove-Item $tmpPath -Force -ErrorAction SilentlyContinue
    return @{ ok = $false; error = "Plik wideo przekracza limit bezpieczenstwa 600 MB." }
  } finally {
    if ($fs) { $fs.Close() }
  }

  if ($fileLen -lt 1024) {
    Remove-Item $tmpPath -Force -ErrorAction SilentlyContinue
    return @{ ok = $false; error = "Pusty plik wideo." }
  }

  $script:FfmpegPath = if ($script:FfmpegPath -and (Test-Path $script:FfmpegPath)) { $script:FfmpegPath } else { Find-FfmpegExe }
  $needsTrim = ($trimVal -ge 1.0 -and $trimVal -le 600.0)

  if ($script:FfmpegPath) {
    $argsList = @("-y", "-i", $tmpPath)
    if ($isNativeMp4 -and -not $needsTrim) {
      $argsList += @("-c", "copy", "-movflags", "+faststart", $finalMp4)
    } else {
      if ($needsTrim) {
        $argsList += @("-ss", $trimVal.ToString("0.00", [System.Globalization.CultureInfo]::InvariantCulture))
      }
      $argsList += @("-vf", "scale=trunc(iw/2)*2:trunc(ih/2)*2", "-c:v", "libx264", "-preset", "veryfast", "-crf", "17", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", $finalMp4)
    }
    try {
      # Bezposrednie wywolanie '&' poprawnie cytuje spacje w sciezkach Windows (np. C:\Users\Jan Kowalski\...)!
      $null = & $script:FfmpegPath @argsList 2>$null
      $ffCode = $LASTEXITCODE
      if ($ffCode -eq 0 -and (Test-Path $finalMp4) -and (Get-Item $finalMp4).Length -gt 1024) {
        Remove-Item $tmpPath -Force -ErrorAction SilentlyContinue
        return @{ ok = $true; path = $finalMp4; filename = ($safeBase + ".mp4"); ext = "mp4"; converted = $true; trimmed = $needsTrim }
      }
    } catch {
      # Pozostaw $tmpPath do ponizszego fallbacku!
    }
  }

  if (-not (Test-Path $tmpPath)) {
    return @{ ok = $false; error = "Nie udalo sie zapisac pliku wideo." }
  }

  if ($isNativeMp4) {
    Move-Item -Path $tmpPath -Destination $finalMp4 -Force
    return @{ ok = $true; path = $finalMp4; filename = ($safeBase + ".mp4"); ext = "mp4"; converted = $false; trimmed = $false }
  }

  $fallbackWebm = Join-Path $videosDir ($safeBase + ".webm")
  Move-Item -Path $tmpPath -Destination $fallbackWebm -Force
  return @{ ok = $true; path = $fallbackWebm; filename = ($safeBase + ".webm"); ext = "webm"; converted = $false; trimmed = $false; needsFfmpeg = $true }
}

function Invoke-SaveImagePng($ctx) {
  if ($ctx.Request.ContentLength64 -gt 26214400) {
    return @{ ok = $false; error = "Zrzut PNG przekracza limit 25 MB." }
  }
  $rawName = $ctx.Request.Headers["X-STH-Filename"]
  $safeBase = Sanitize-BaseName $rawName
  $finalPng = Join-Path $videosDir ($safeBase + ".png")
  $tmpPng = Join-Path $videosDir ("_tmp_png_" + [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() + "_" + $safeBase + ".png")
  if (-not (Test-Path $videosDir)) { New-Item -ItemType Directory -Path $videosDir -Force | Out-Null }
  $fs = [System.IO.File]::Create($tmpPng)
  try {
    $null = Copy-StreamWithLimit $ctx.Request.InputStream $fs 26214400
  } catch {
    $fs.Close()
    Remove-Item $tmpPng -Force -ErrorAction SilentlyContinue
    return @{ ok = $false; error = "Zrzut PNG przekracza limit 25 MB." }
  } finally {
    if ($fs) { $fs.Close() }
  }
  Move-Item -Path $tmpPng -Destination $finalPng -Force
  return @{ ok = $true; path = $finalPng; filename = ($safeBase + ".png") }
}

$null = Invoke-ZipAutoUpdate

$listener = $null
$prefix = $null
$activePort = $StartPort
for ($p = $StartPort; $p -le ($StartPort + 20); $p++) {
  $candidate = New-Object System.Net.HttpListener
  $tryPrefix = "http://127.0.0.1:$p/"
  $candidate.Prefixes.Add($tryPrefix)
  try {
    $candidate.Start()
    $listener = $candidate
    $prefix = $tryPrefix
    $activePort = $p
    break
  } catch {
    try { $candidate.Close() } catch {}
  }
}

if (-not $listener) {
  Write-Host "[BLAD] Nie udalo sie uruchomic lokalnego serwera na portach $StartPort..$($StartPort+20)." -ForegroundColor Red
  exit 1
}

$appVerBanner = Get-CurrentAppVersion
$ffStatus = if ($script:FfmpegPath) { "AKTYWNY (100% MP4 H.264!)" } else { "Natywny MP4 przegladarki (zbuduj EXE lub zainstaluj ffmpeg dla konwersji WebM->MP4)" }
Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host " Sylwester Ticker Hunter PRO v$appVerBanner (Hardened): $prefix" -ForegroundColor Green
Write-Host " FFmpeg MP4: $ffStatus" -ForegroundColor Yellow
Write-Host " Folder nagran: $videosDir" -ForegroundColor Cyan
Write-Host " Folder aktualizacji: $updateDir" -ForegroundColor Magenta
Write-Host "==================================================================" -ForegroundColor Cyan

$chromePaths = @(
  "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
  "$env:ProgramFiles(x86)\Google\Chrome\Application\chrome.exe",
  "$env:LocalAppData\Google\Chrome\Application\chrome.exe"
)
$edgePaths = @(
  "$env:ProgramFiles(x86)\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
)

$browser = ($chromePaths + $edgePaths) | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($browser) {
  Start-Process $browser -ArgumentList "--app=$prefix", "--window-size=1460,950"
} else {
  Start-Process $prefix
}

function Send-Json($ctx, $obj, [int]$StatusCode = 200) {
  $json = ($obj | ConvertTo-Json -Compress)
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
  $ctx.Response.StatusCode = $StatusCode
  $ctx.Response.ContentType = "application/json; charset=utf-8"
  Add-SecurityHeaders $ctx $false
  $ctx.Response.ContentLength64 = $bytes.Length
  $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
}

function Test-ApiAuth($ctx) {
  $hostHdr = $ctx.Request.Headers["Host"]
  if ($hostHdr -ne "127.0.0.1:$activePort" -and $hostHdr -ne "localhost:$activePort") { return $false }
  $tok = $ctx.Request.Headers["X-STH-Token"]
  if ($tok -ne $script:SessionToken) { return $false }
  $origin = $ctx.Request.Headers["Origin"]
  if ($origin -and $origin -ne "http://127.0.0.1:$activePort" -and $origin -ne "http://localhost:$activePort") { return $false }
  return $true
}

try {
  while ($listener.IsListening) {
    $ctx = $null
    try {
      $ctx = $listener.GetContext()
      $reqPath = $ctx.Request.Url.AbsolutePath

      if ($reqPath -eq "/favicon.ico") {
        if (Test-Path $faviconPath -PathType Leaf) {
          $icoBytes = [System.IO.File]::ReadAllBytes($faviconPath)
          $ctx.Response.StatusCode = 200
          $ctx.Response.ContentType = "image/x-icon"
          Add-SecurityHeaders $ctx $false
          $ctx.Response.ContentLength64 = $icoBytes.Length
          $ctx.Response.OutputStream.Write($icoBytes, 0, $icoBytes.Length)
        } else {
          $ctx.Response.StatusCode = 204
        }
        $ctx.Response.OutputStream.Close()
        continue
      }

      if ($reqPath.StartsWith("/api/")) {
        if (-not (Test-RateLimit)) {
          Send-Json $ctx @{ ok = $false; error = "Zbyt wiele zapytan (Rate Limit)." } 429
          $ctx.Response.OutputStream.Close()
          continue
        }
        if (-not (Test-ApiAuth $ctx)) {
          Send-Json $ctx @{ ok = $false; error = "Brak autoryzacji CSRF." } 403
          $ctx.Response.OutputStream.Close()
          continue
        }

        if ($reqPath -eq "/api/check-update") {
          Send-Json $ctx (Invoke-ZipAutoUpdate)
        } elseif ($reqPath -eq "/api/open-update-folder") {
          if (-not (Test-Path $updateDir)) { New-Item -ItemType Directory -Path $updateDir -Force | Out-Null }
          Start-Process explorer.exe -ArgumentList "`"$updateDir`""
          Send-Json $ctx @{ ok = $true }
        } elseif ($reqPath -eq "/api/open-output-folder") {
          if (-not (Test-Path $videosDir)) { New-Item -ItemType Directory -Path $videosDir -Force | Out-Null }
          Start-Process explorer.exe -ArgumentList "`"$videosDir`""
          Send-Json $ctx @{ ok = $true; path = $videosDir }
        } elseif ($reqPath -eq "/api/save-video-mp4" -and $ctx.Request.HttpMethod -eq "POST") {
          Send-Json $ctx (Invoke-SaveVideoMp4 $ctx)
        } elseif ($reqPath -eq "/api/save-image-png" -and $ctx.Request.HttpMethod -eq "POST") {
          Send-Json $ctx (Invoke-SaveImagePng $ctx)
        } elseif ($reqPath -eq "/api/github-repo") {
          if ($ctx.Request.HttpMethod -eq "POST") {
            $mem = New-Object System.IO.MemoryStream
            try {
              $null = Copy-StreamWithLimit $ctx.Request.InputStream $mem 4096
              $rawBody = [System.Text.Encoding]::UTF8.GetString($mem.ToArray())
            } finally {
              $mem.Dispose()
            }
            $parsed = if ($rawBody) { $rawBody | ConvertFrom-Json } else { $null }
            $slug = if ($parsed -and $parsed.repo) { [string]$parsed.repo } else { "" }
            Send-Json $ctx (Set-ConfiguredGithubRepo $slug)
          } else {
            Send-Json $ctx @{ ok = $true; repo = (Get-ConfiguredGithubRepo); version = (Get-CurrentAppVersion); hasFfmpeg = [bool]$script:FfmpegPath }
          }
        } elseif ($reqPath -eq "/api/github-check") {
          $qRepo = $ctx.Request.QueryString["repo"]
          Send-Json $ctx (Invoke-GithubReleaseCheck $qRepo)
        } elseif ($reqPath -eq "/api/github-install") {
          $qRepo = $ctx.Request.QueryString["repo"]
          Send-Json $ctx (Invoke-GithubReleaseInstall $qRepo)
        } else {
          Send-Json $ctx @{ ok = $false; error = "Nieznany endpoint." } 404
        }
        $ctx.Response.OutputStream.Close()
        continue
      }

      if ($reqPath -eq "/" -or [string]::IsNullOrWhiteSpace($reqPath)) {
        $reqPath = "/index.html"
      }
      $cleanPath = $reqPath.TrimStart("/").Replace("/", "\")
      $candidatePath = [System.IO.Path]::GetFullPath((Join-Path $rootFull $cleanPath))

      if ($candidatePath.StartsWith($rootFullPrefix, [System.StringComparison]::OrdinalIgnoreCase) -and (Test-Path $candidatePath -PathType Leaf)) {
        $ext = [System.IO.Path]::GetExtension($candidatePath).ToLower()
        if ($ext -eq ".html") {
          $htmlText = [System.IO.File]::ReadAllText($candidatePath, [System.Text.Encoding]::UTF8)
          $metaTag = "<meta name=`"sth-csrf`" content=`"$($script:SessionToken)`" />"
          $htmlText = $htmlText.Replace("<!--STH_CSRF_META-->", $metaTag)
          $bytes = [System.Text.Encoding]::UTF8.GetBytes($htmlText)
          $ctx.Response.ContentType = "text/html; charset=utf-8"
          Add-SecurityHeaders $ctx $true
        } else {
          $bytes = [System.IO.File]::ReadAllBytes($candidatePath)
          switch ($ext) {
            ".js"  { $ctx.Response.ContentType = "application/javascript; charset=utf-8" }
            ".css" { $ctx.Response.ContentType = "text/css; charset=utf-8" }
            default { $ctx.Response.ContentType = "application/octet-stream" }
          }
          Add-SecurityHeaders $ctx $false
        }
        $ctx.Response.ContentLength64 = $bytes.Length
        $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
      } else {
        $ctx.Response.StatusCode = 404
      }
      $ctx.Response.OutputStream.Close()
    } catch {
      if ($ctx) { try { $ctx.Response.Abort() } catch {} }
    }
  }
} finally {
  if ($listener) {
    try { $listener.Stop() } catch {}
    try { $listener.Close() } catch {}
  }
}
