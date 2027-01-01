const { app, BrowserWindow, ipcMain, desktopCapturer, session, powerSaveBlocker, shell, safeStorage } = require('electron');
const path = require('path');
const fs = require('fs');
const https = require('https');
const os = require('os');
const { spawn } = require('child_process');

let ffmpegPath = null;
try {
  const rawFfmpeg = require('ffmpeg-static');
  if (rawFfmpeg) {
    ffmpegPath = rawFfmpeg.replace('app.asar', 'app.asar.unpacked');
  }
} catch (e) {
  ffmpegPath = null;
}

const pkgJson = (() => {
  try { return JSON.parse(fs.readFileSync(path.join(__dirname, 'package.json'), 'utf8').replace(/^\uFEFF/, '')); }
  catch (e) { return { version: '1.3.5', githubRepo: 'Sn6000w/TVP-2-TEXT-BOT' }; }
})();
const APP_VER = pkgJson.version || '1.3.5';
const USER_AGENT = `SylwesterTickerHunterPRO-Updater/${APP_VER}`;
const MAX_VIDEO_BYTES = 600 * 1024 * 1024;

const REPO_SLUG_RE = /^[A-Za-z0-9_.-]{1,100}\/[A-Za-z0-9_.-]{1,100}$/;
const MAX_ZIP_BYTES = 25 * 1024 * 1024; // 25 MB limit

let mainWindow = null;
let selectedSourceId = null;
let powerSaveId = null;
let updateCheckBusy = false;
let updateWatchTimer = null;
const processedZipSignatures = new Set();

function getOutputDir() {
  const outDir = path.join(app.getPath('videos'), 'SylwesterTickerHunter');
  if (!fs.existsSync(outDir)) fs.mkdirSync(outDir, { recursive: true });
  return outDir;
}

function getUpdateDir() {
  return path.join(app.getPath('downloads'), 'TVP 2 #1 - Updates');
}

function getLiveAppDir() {
  const dir = path.join(app.getPath('userData'), 'live_app');
  if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
  return dir;
}

function getSecretKeyPath() {
  return path.join(app.getPath('userData'), 'gemini_key.enc');
}

function getConfigPath() {
  return path.join(app.getPath('userData'), 'app_config.json');
}

function readAppConfig() {
  try {
    if (fs.existsSync(getConfigPath())) {
      const cfg = JSON.parse(fs.readFileSync(getConfigPath(), 'utf8'));
      return cfg && typeof cfg === 'object' ? cfg : {};
    }
  } catch (e) {}
  return {};
}

function writeAppConfig(patch) {
  const cur = readAppConfig();
  const next = { ...cur, ...patch };
  fs.writeFileSync(getConfigPath(), JSON.stringify(next, null, 2), 'utf8');
  return next;
}

function getConfiguredGithubRepo() {
  const cfg = readAppConfig();
  if (typeof cfg.githubRepo === 'string' && REPO_SLUG_RE.test(cfg.githubRepo.trim())) {
    return cfg.githubRepo.trim();
  }
  if (typeof pkgJson.githubRepo === 'string' && REPO_SLUG_RE.test(pkgJson.githubRepo.trim())) {
    return pkgJson.githubRepo.trim();
  }
  return 'Sn6000w/TVP-2-TEXT-BOT';
}

function extractVersionTuple(htmlPath) {
  try {
    const head = fs.readFileSync(htmlPath, 'utf8').slice(0, 4000);
    const m = head.match(/PRO\s+v(\d+)\.(\d+)(?:\.(\d+))?/i);
    if (m) return [Number(m[1]), Number(m[2]), Number(m[3] || 0)];
  } catch (e) {}
  return [0, 0, 0];
}

function parseSemverTuple(verStr) {
  const m = String(verStr || '').match(/(\d+)\.(\d+)(?:\.(\d+))?/);
  if (!m) return [0, 0, 0];
  return [Number(m[1]), Number(m[2]), Number(m[3] || 0)];
}

function compareTuples(a, b) {
  for (let i = 0; i < 3; i++) {
    if ((a[i] || 0) !== (b[i] || 0)) return (a[i] || 0) - (b[i] || 0);
  }
  return 0;
}

function getActiveIndexHtmlPath() {
  const bundledHtml = path.join(__dirname, 'app', 'index.html');
  const overrideHtml = path.join(getLiveAppDir(), 'index.html');
  if (fs.existsSync(overrideHtml) && fs.statSync(overrideHtml).size > 2000) {
    const liveVer = extractVersionTuple(overrideHtml);
    const bundledVer = extractVersionTuple(bundledHtml);
    if (compareTuples(liveVer, bundledVer) >= 0) {
      return overrideHtml;
    }
  }
  return bundledHtml;
}

function getCurrentAppVersion() {
  const activePath = getActiveIndexHtmlPath();
  const t = extractVersionTuple(activePath);
  if (t[0] > 0) return `${t[0]}.${t[1]}.${t[2]}`;
  return APP_VER;
}

async function deleteFileWithRetry(filePath, retries = 3) {
  for (let attempt = 0; attempt < retries; attempt++) {
    try {
      if (fs.existsSync(filePath)) fs.unlinkSync(filePath);
      return true;
    } catch (e) {
      await new Promise(r => setTimeout(r, 250));
    }
  }
  return false;
}

// ZIP-Slip-safe selective extraction via PowerShell ZipFile (only extracts validated index.html!)
function extractSafeIndexHtmlFromZip(zipPath, outHtmlPath) {
  return new Promise((resolve, reject) => {
    const psScript = `
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::OpenRead($env:STH_ZIP)
try {
  $totalSize = 0L
  $targetEntry = $null
  $zipVer = ''
  foreach ($entry in $zip.Entries) {
    $norm = $entry.FullName.Replace('\\', '/')
    $segs = $norm -split '/'
    if ($norm.Contains([char]0) -or ($segs -contains '..') -or $norm.StartsWith('/') -or $norm -match '^[A-Za-z]:') {
      throw "Niebezpieczna sciezka w archiwum ZIP (ochrona ZIP-Slip): $norm"
    }
    $totalSize += $entry.Length
    if ($totalSize -gt 35000000) {
      throw "Archiwum ZIP przekracza dozwolony rozmiar 35 MB."
    }
    $leaf = [System.IO.Path]::GetFileName($norm)
    if ($leaf -ieq 'index.html' -and $entry.Length -ge 2000 -and -not $targetEntry) {
      $targetEntry = $entry
    }
    if (($leaf -ieq 'version.json' -or $leaf -ieq 'package.json') -and $entry.Length -lt 65536 -and -not $zipVer) {
      $srV = New-Object System.IO.StreamReader($entry.Open(), [System.Text.Encoding]::UTF8)
      try {
        $jObj = ($srV.ReadToEnd() -replace "^\\uFEFF", "") | ConvertFrom-Json
        if ($jObj.version -and ([string]$jObj.version -match '^\\d+\\.\\d+(?:\\.\\d+)?$')) { $zipVer = [string]$jObj.version }
      } catch {} finally { $srV.Close() }
    }
  }
  if (-not $targetEntry) { throw "Brak prawidlowego pliku index.html w paczce ZIP." }
  $srCheck = New-Object System.IO.StreamReader($targetEntry.Open(), [System.Text.Encoding]::UTF8)
  try { $extractedText = $srCheck.ReadToEnd() } finally { $srCheck.Close() }
  if ($extractedText -notmatch 'Sylwester Ticker Hunter' -and $extractedText -notmatch 'sth-csrf') {
    throw "Plik index.html w paczce ZIP nie nalezy do aplikacji TVP-2-TEXT-BOT."
  }
  if (-not $zipVer -and $extractedText -match 'PRO\\s+v(\\d+\\.\\d+(?:\\.\\d+)?)') {
    $zipVer = $Matches[1]
  }
  if ($env:STH_MIN_VER -and $zipVer) {
    $pa = @(0,0,0); $pb = @(0,0,0)
    if ($zipVer -match '(\\d+)\\.(\\d+)(?:\\.(\\d+))?') { $pa = @([int]$Matches[1], [int]$Matches[2], $(if ($Matches[3]) { [int]$Matches[3] } else { 0 })) }
    if ($env:STH_MIN_VER -match '(\\d+)\\.(\\d+)(?:\\.(\\d+))?') { $pb = @([int]$Matches[1], [int]$Matches[2], $(if ($Matches[3]) { [int]$Matches[3] } else { 0 })) }
    $cmp = 0
    for ($i = 0; $i -lt 3; $i++) { if ($pa[$i] -ne $pb[$i]) { $cmp = $pa[$i] - $pb[$i]; break } }
    if ($cmp -le 0) {
      Write-Output "SKIP_NOT_NEWER:$zipVer"
      exit 0
    }
  }
  [System.IO.Compression.ZipFileExtensions]::ExtractToFile($targetEntry, $env:STH_OUT_HTML, $true)
  Write-Output "UPDATED:$zipVer"
} finally {
  $zip.Dispose()
}
`;
    const proc = spawn('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', psScript], {
      windowsHide: true,
      env: { ...process.env, STH_ZIP: zipPath, STH_OUT_HTML: outHtmlPath, STH_MIN_VER: getCurrentAppVersion() }
    });
    let outTxt = '';
    let errTxt = '';
    proc.stdout.on('data', d => { outTxt += d.toString(); });
    proc.stderr.on('data', d => { errTxt += d.toString().slice(-400); });
    proc.on('close', code => {
      if (code === 0 && outTxt.includes('SKIP_NOT_NEWER:')) {
        const m = outTxt.match(/SKIP_NOT_NEWER:([^\r\n]+)/);
        resolve({ skipped: true, version: m ? m[1].trim() : '' });
      } else if (code === 0 && fs.existsSync(outHtmlPath) && fs.statSync(outHtmlPath).size > 2000) {
        const m = outTxt.match(/UPDATED:([^\r\n]*)/);
        resolve({ skipped: false, version: m ? m[1].trim() : '' });
      } else {
        reject(new Error(errTxt.trim() || `Rozpakowanie nie powiodlo sie (kod ${code})`));
      }
    });
    proc.on('error', reject);
  });
}

async function checkAndApplyZipUpdates(zipPathOverride = null) {
  if (updateCheckBusy) return { updated: false };
  updateCheckBusy = true;
  let tempHtml = null;
  try {
    let newest = null;
    let allZips = [];
    if (zipPathOverride) {
      if (!fs.existsSync(zipPathOverride)) return { updated: false };
      const st = fs.statSync(zipPathOverride);
      newest = { name: path.basename(zipPathOverride), full: zipPathOverride, size: st.size, sig: `override|${st.size}|${Math.floor(st.mtimeMs)}` };
    } else {
      const upDir = getUpdateDir();
      if (!fs.existsSync(upDir)) return { updated: false };

      allZips = fs.readdirSync(upDir)
        .filter(f => f.toLowerCase().endsWith('.zip'))
        .map(f => {
          const full = path.join(upDir, f);
          try {
            const st = fs.statSync(full);
            return { name: f, full, mtime: st.mtimeMs, size: st.size, sig: `${f}|${st.size}|${Math.floor(st.mtimeMs)}` };
          } catch (e) { return null; }
        })
        .filter(x => x && x.size > 2000 && x.size <= MAX_ZIP_BYTES)
        .sort((a, b) => b.mtime - a.mtime);

      const freshFiles = allZips.filter(x => !processedZipSignatures.has(x.sig));
      if (freshFiles.length === 0) return { updated: false };

      newest = freshFiles[0];
      await new Promise(r => setTimeout(r, 450));
      const sizeAfter = fs.existsSync(newest.full) ? fs.statSync(newest.full).size : 0;
      if (sizeAfter !== newest.size || sizeAfter < 2000 || sizeAfter > MAX_ZIP_BYTES) {
        return { updated: false, pending: true };
      }
    }

    tempHtml = path.join(os.tmpdir(), `tvp1_staging_${Date.now()}.html`);
    const liveHtml = path.join(getLiveAppDir(), 'index.html');
    try {
      const extRes = await extractSafeIndexHtmlFromZip(newest.full, tempHtml);
      if (extRes && extRes.skipped) {
        processedZipSignatures.add(newest.sig);
        return { updated: false, skippedOlder: true, version: extRes.version };
      }
      try {
        fs.renameSync(tempHtml, liveHtml);
      } catch (renErr) {
        fs.copyFileSync(tempHtml, liveHtml);
        try { fs.unlinkSync(tempHtml); } catch (e) {}
      }
      tempHtml = null;

      if (!zipPathOverride) {
        for (const item of allZips) {
          processedZipSignatures.add(item.sig);
          await deleteFileWithRetry(item.full, 3);
        }
      }

      if (mainWindow && !mainWindow.isDestroyed()) {
        mainWindow.loadFile(liveHtml, { query: { updatedFrom: newest.name } });
      }
      return { updated: true, file: newest.name, version: extRes ? extRes.version : '', cleaned: allZips.length };
    } catch (err) {
      processedZipSignatures.add(newest.sig);
      return { updated: false, error: err.message };
    }
  } catch (err) {
    return { updated: false, error: err.message };
  } finally {
    if (tempHtml) { try { if (fs.existsSync(tempHtml)) fs.unlinkSync(tempHtml); } catch (e) {} }
    updateCheckBusy = false;
  }
}

// Strict HTTPS JSON fetch helper (GitHub Releases API)
function httpsGetJson(urlStr, redirectsLeft = 3) {
  return new Promise((resolve, reject) => {
    let parsed;
    try { parsed = new URL(urlStr); } catch (e) { return reject(new Error('Nieprawidlowy adres URL.')); }
    if (parsed.protocol !== 'https:') return reject(new Error('Wymagane polaczenie HTTPS.'));
    const allowedHosts = ['api.github.com', 'github.com', 'codeload.github.com', 'objects.githubusercontent.com', 'release-assets.githubusercontent.com'];
    if (!allowedHosts.includes(parsed.hostname)) return reject(new Error('Niedozwolony host aktualizacji.'));

    const req = https.get(parsed, {
      headers: {
        'User-Agent': USER_AGENT,
        'Accept': 'application/vnd.github+json'
      },
      timeout: 8000
    }, (res) => {
      if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location && redirectsLeft > 0) {
        res.resume();
        return resolve(httpsGetJson(res.headers.location, redirectsLeft - 1));
      }
      let body = '';
      res.on('data', chunk => {
        body += chunk.toString('utf8');
        if (body.length > 2 * 1024 * 1024) { req.destroy(); reject(new Error('Odpowiedz API za duza.')); }
      });
      res.on('end', () => {
        if (res.statusCode < 200 || res.statusCode >= 300) {
          return reject(new Error(`GitHub API HTTP ${res.statusCode}`));
        }
        try { resolve(JSON.parse(body)); } catch (e) { reject(new Error('Nieprawidlowy JSON z GitHub.')); }
      });
    });
    req.on('timeout', () => { req.destroy(); reject(new Error('Timeout polaczenia z GitHub.')); });
    req.on('error', reject);
  });
}

function httpsDownloadFile(urlStr, destPath, redirectsLeft = 5) {
  return new Promise((resolve, reject) => {
    let parsed;
    try { parsed = new URL(urlStr); } catch (e) { return reject(new Error('Nieprawidlowy adres pobierania.')); }
    if (parsed.protocol !== 'https:') return reject(new Error('Pobieranie dozwolone tylko przez HTTPS.'));
    const allowedHosts = ['github.com', 'api.github.com', 'codeload.github.com', 'objects.githubusercontent.com', 'release-assets.githubusercontent.com'];
    if (!allowedHosts.includes(parsed.hostname)) return reject(new Error(`Niedozwolony host: ${parsed.hostname}`));

    let settled = false;
    const fail = (err) => {
      if (settled) return;
      settled = true;
      reject(err);
    };

    const req = https.get(parsed, {
      headers: { 'User-Agent': USER_AGENT },
      timeout: 20000
    }, (res) => {
      if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location && redirectsLeft > 0) {
        res.resume();
        settled = true;
        return resolve(httpsDownloadFile(res.headers.location, destPath, redirectsLeft - 1));
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        res.resume();
        return fail(new Error(`Blad pobierania GitHub HTTP ${res.statusCode}`));
      }
      let total = 0;
      const out = fs.createWriteStream(destPath);
      res.on('data', chunk => {
        if (settled) return;
        total += chunk.length;
        if (total > MAX_ZIP_BYTES) {
          res.unpipe(out);
          req.destroy();
          out.destroy();
          try { if (fs.existsSync(destPath)) fs.unlinkSync(destPath); } catch (e) {}
          fail(new Error('Pobrany plik przekracza limit 25 MB.'));
        }
      });
      res.pipe(out);
      out.on('finish', () => {
        if (settled) return;
        out.close(() => { settled = true; resolve(destPath); });
      });
      out.on('error', err => {
        try { if (fs.existsSync(destPath)) fs.unlinkSync(destPath); } catch (e) {}
        fail(err);
      });
    });
    req.on('timeout', () => {
      req.destroy();
      try { if (fs.existsSync(destPath)) fs.unlinkSync(destPath); } catch (e) {}
      fail(new Error('Timeout pobierania z GitHub.'));
    });
    req.on('error', fail);
  });
}

async function checkGithubRelease(repoOverride) {
  const repo = (repoOverride && REPO_SLUG_RE.test(String(repoOverride).trim()))
    ? String(repoOverride).trim()
    : getConfiguredGithubRepo();
  if (!repo) {
    return { ok: false, unconfigured: true, currentVersion: getCurrentAppVersion() };
  }
  const rel = await httpsGetJson(`https://api.github.com/repos/${repo}/releases/latest`);
  const tag = String(rel.tag_name || rel.name || '');
  const latestVerTuple = parseSemverTuple(tag);
  const currentVerStr = getCurrentAppVersion();
  const currentVerTuple = parseSemverTuple(currentVerStr);
  const hasUpdate = compareTuples(latestVerTuple, currentVerTuple) > 0;

  let zipUrl = '';
  const assets = Array.isArray(rel.assets) ? rel.assets : [];
  const zipAsset = assets.find(a => a && typeof a.name === 'string' && a.name.toLowerCase().endsWith('.zip') && typeof a.browser_download_url === 'string');
  if (zipAsset) zipUrl = zipAsset.browser_download_url;
  else if (typeof rel.zipball_url === 'string') zipUrl = rel.zipball_url;

  return {
    ok: true,
    repo,
    currentVersion: currentVerStr,
    latestTag: tag,
    latestVersion: `${latestVerTuple[0]}.${latestVerTuple[1]}.${latestVerTuple[2]}`,
    hasUpdate,
    zipUrl,
    htmlUrl: typeof rel.html_url === 'string' ? rel.html_url : `https://github.com/${repo}/releases`
  };
}

function sanitizeBaseName(name) {
  let base = String(name || 'pozdrowienie')
    .replace(/\.(mp4|webm|png)$/i, '')
    .replace(/[<>:"/\\|?*\x00-\x1F]+/g, '_')
    .replace(/[\s.]+$/g, '')
    .trim();
  if (!base || /^(con|prn|aux|nul|com[1-9]|lpt[1-9])$/i.test(base)) {
    base = 'nagranie_' + Date.now();
  }
  return base.slice(0, 120);
}

function createWindow() {
  const winIconPath = path.join(__dirname, 'assets', 'icon.png');
  const winOpts = {
    width: 1460,
    height: 950,
    minWidth: 1060,
    minHeight: 720,
    backgroundColor: '#080c15',
    title: `Sylwester Ticker Hunter PRO v${APP_VER}`,
    autoHideMenuBar: true,
    webPreferences: {
      preload: path.join(__dirname, 'preload.js'),
      contextIsolation: true,
      nodeIntegration: false,
      webSecurity: true,
      allowRunningInsecureContent: false,
      devTools: !app.isPackaged,
      backgroundThrottling: false
    }
  };
  if (fs.existsSync(winIconPath)) winOpts.icon = winIconPath;
  mainWindow = new BrowserWindow(winOpts);

  // Security Headers na wszystkich odpowiedziach
  session.defaultSession.webRequest.onHeadersReceived((details, callback) => {
    const headers = { ...(details.responseHeaders || {}) };
    headers['X-Content-Type-Options'] = ['nosniff'];
    headers['X-Frame-Options'] = ['DENY'];
    headers['Referrer-Policy'] = ['no-referrer'];
    callback({ responseHeaders: headers });
  });

  // Blokada otwierania obcych stron / przekierowań (ochrona przed XSS / Phishing)
  mainWindow.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
  mainWindow.webContents.on('will-navigate', (event, navUrl) => {
    if (!navUrl.startsWith('file://')) {
      event.preventDefault();
    }
  });

  session.defaultSession.setPermissionRequestHandler((webContents, permission, callback) => {
    const allowed = ['display-capture', 'notifications', 'mediaKeySystem'];
    callback(allowed.includes(permission));
  });

  session.defaultSession.setDisplayMediaRequestHandler(async (request, callback) => {
    try {
      const sources = await desktopCapturer.getSources({ types: ['screen', 'window'] });
      let chosen = null;
      if (selectedSourceId === '__PRIMARY_SCREEN__') {
        chosen = sources.find(s => s.id.startsWith('screen:')) || sources[0];
      } else if (selectedSourceId) {
        chosen = sources.find(s => s.id === selectedSourceId);
      }
      if (!chosen) {
        chosen = sources.find(s => s.id.startsWith('screen:')) || sources[0];
      }
      if (!chosen) {
        callback({});
        return;
      }
      const wantsAudio = !!(request && request.audioRequested);
      callback(wantsAudio ? { video: chosen, audio: 'loopback' } : { video: chosen });
    } catch (err) {
      callback({});
    }
  });

  mainWindow.loadFile(getActiveIndexHtmlPath());

  mainWindow.on('closed', () => {
    mainWindow = null;
  });
}

// ========= BEZPIECZNE IPC HANDLERY (WALIDACJA WSZYSTKICH DANYCH WEJŚCIOWYCH) =========
ipcMain.handle('get-desktop-sources', async () => {
  const sources = await desktopCapturer.getSources({
    types: ['screen', 'window'],
    thumbnailSize: { width: 384, height: 216 },
    fetchWindowIcons: false
  });
  return sources.map(s => ({
    id: s.id,
    name: s.name,
    isScreen: s.id.startsWith('screen:'),
    thumbnail: s.thumbnail.toDataURL()
  }));
});

ipcMain.handle('set-selected-source', async (event, sourceId) => {
  if (typeof sourceId !== 'string' || sourceId.length > 200) return false;
  selectedSourceId = sourceId;
  return true;
});

ipcMain.handle('open-output-folder', async () => {
  const dir = getOutputDir();
  await shell.openPath(dir);
  return dir;
});

ipcMain.handle('open-update-folder', async () => {
  const dir = getUpdateDir();
  if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
  await shell.openPath(dir);
  return dir;
});

ipcMain.handle('check-updates-now', async () => {
  return await checkAndApplyZipUpdates();
});

// Szyfrowanie klucza API za pomocą Windows DPAPI (Electron safeStorage)
ipcMain.handle('save-secure-key', async (event, keyText) => {
  try {
    const clean = typeof keyText === 'string' ? keyText.trim().slice(0, 256) : '';
    const p = getSecretKeyPath();
    if (!clean) {
      if (fs.existsSync(p)) fs.unlinkSync(p);
      return { ok: true, encrypted: true };
    }
    if (safeStorage.isEncryptionAvailable()) {
      const enc = safeStorage.encryptString(clean);
      fs.writeFileSync(p, enc);
      return { ok: true, encrypted: true };
    }
    return { ok: false, encrypted: false };
  } catch (e) {
    return { ok: false, error: 'Blad szyfrowania klucza.' };
  }
});

ipcMain.handle('load-secure-key', async () => {
  try {
    const p = getSecretKeyPath();
    if (!fs.existsSync(p)) return '';
    if (!safeStorage.isEncryptionAvailable()) return '';
    const buf = fs.readFileSync(p);
    return safeStorage.decryptString(buf);
  } catch (e) {
    return '';
  }
});

// GitHub Auto-Updater IPC
ipcMain.handle('get-github-repo', async () => {
  return { repo: getConfiguredGithubRepo(), version: getCurrentAppVersion() };
});

ipcMain.handle('set-github-repo', async (event, repoSlug) => {
  const clean = typeof repoSlug === 'string' ? repoSlug.trim() : '';
  if (clean && !REPO_SLUG_RE.test(clean)) {
    return { ok: false, error: 'Nieprawidlowy format repozytorium (uzyj: uzytkownik/nazwa-repo).' };
  }
  writeAppConfig({ githubRepo: clean });
  return { ok: true, repo: clean };
});

ipcMain.handle('check-github-update', async (event, repoOverride) => {
  try {
    return await checkGithubRelease(repoOverride);
  } catch (err) {
    return { ok: false, error: err.message };
  }
});

ipcMain.handle('install-github-update', async (event, repoOverride) => {
  const safeTag = `tvp1_gh_${Date.now()}`;
  const dlPath = path.join(os.tmpdir(), `${safeTag}.zip`);
  try {
    const info = await checkGithubRelease(repoOverride);
    if (!info.ok) return info;
    if (!info.hasUpdate) return { ok: true, updated: false, skippedOlder: true, latestTag: info.latestTag };
    if (!info.zipUrl) return { ok: false, error: 'Wydanie GitHub nie zawiera paczki .zip.' };
    await httpsDownloadFile(info.zipUrl, dlPath);
    const applyRes = await checkAndApplyZipUpdates(dlPath);
    return { ok: !!(applyRes.updated || applyRes.skippedOlder), ...applyRes, latestTag: info.latestTag };
  } catch (err) {
    return { ok: false, error: err.message };
  } finally {
    try { if (fs.existsSync(dlPath)) fs.unlinkSync(dlPath); } catch (e) {}
  }
});

ipcMain.handle('save-video-mp4', async (event, payload) => {
  try {
    if (!payload || typeof payload !== 'object') {
      return { ok: false, error: 'Nieprawidlowe dane wideo.' };
    }
    const { filename, binaryData, isNativeMp4H264, trimStartSec = 0 } = payload;
    if (!binaryData || !(binaryData instanceof Uint8Array || Buffer.isBuffer(binaryData) || binaryData instanceof ArrayBuffer)) {
      return { ok: false, error: 'Nieprawidlowy bufor wideo.' };
    }
    const outDir = getOutputDir();
    const safeBase = sanitizeBaseName(filename);
    const finalMp4Path = path.join(outDir, `${safeBase}.mp4`);
    const buffer = Buffer.isBuffer(binaryData) ? binaryData : Buffer.from(binaryData);
    if (!buffer || buffer.length < 1024) {
      return { ok: false, error: 'Pusty lub zbyt maly plik wideo (<1 KB).' };
    }
    if (buffer.length > MAX_VIDEO_BYTES) {
      return { ok: false, error: 'Plik wideo przekracza limit bezpieczenstwa 600 MB.' };
    }
    const rawExt = isNativeMp4H264 ? '.mp4' : '.webm';

    if (!ffmpegPath || !fs.existsSync(ffmpegPath)) {
      const directPath = path.join(outDir, `${safeBase}${rawExt}`);
      fs.writeFileSync(directPath, buffer);
      return { ok: true, path: directPath, converted: false };
    }

    const tempInput = path.join(outDir, `_tmp_${Date.now()}_${Math.floor(Math.random() * 10000)}_${safeBase}${rawExt}`);
    fs.writeFileSync(tempInput, buffer);

    const safeTrim = Number.isFinite(Number(trimStartSec)) && Number(trimStartSec) >= 1.0 && Number(trimStartSec) <= 600
      ? Number(trimStartSec).toFixed(2)
      : null;

    let args;
    if (isNativeMp4H264 && !safeTrim) {
      args = ['-y', '-i', tempInput, '-c', 'copy', '-movflags', '+faststart', finalMp4Path];
    } else {
      args = ['-y', '-i', tempInput];
      if (safeTrim) args.push('-ss', safeTrim);
      args.push(
        '-vf', 'scale=trunc(iw/2)*2:trunc(ih/2)*2',
        '-c:v', 'libx264',
        '-preset', 'veryfast',
        '-crf', '17',
        '-pix_fmt', 'yuv420p',
        '-c:a', 'aac',
        '-b:a', '192k',
        '-movflags', '+faststart',
        finalMp4Path
      );
    }

    const result = await new Promise((resolve) => {
      const proc = spawn(ffmpegPath, args, { windowsHide: true });
      let stderr = '';
      proc.stderr.on('data', (d) => { stderr = (stderr + d.toString()).slice(-1000); });
      proc.on('close', (code) => {
        try { fs.unlinkSync(tempInput); } catch (e) {}
        if (code === 0 && fs.existsSync(finalMp4Path) && fs.statSync(finalMp4Path).size > 1024) {
          resolve({ ok: true, path: finalMp4Path, converted: true, trimmed: !!safeTrim });
        } else {
          try {
            const fallbackPath = path.join(outDir, `${safeBase}${rawExt}`);
            fs.writeFileSync(fallbackPath, buffer);
            resolve({ ok: true, path: fallbackPath, converted: false });
          } catch (wErr) {
            resolve({ ok: false, error: 'Blad zapisu pliku zapasowego wideo.' });
          }
        }
      });
      proc.on('error', () => {
        try { fs.unlinkSync(tempInput); } catch (e) {}
        try {
          const fallbackPath = path.join(outDir, `${safeBase}${rawExt}`);
          fs.writeFileSync(fallbackPath, buffer);
          resolve({ ok: true, path: fallbackPath, converted: false });
        } catch (wErr) {
          resolve({ ok: false, error: 'Blad zapisu pliku zapasowego wideo.' });
        }
      });
    });

    return result;
  } catch (err) {
    return { ok: false, error: 'Blad zapisu wideo.' };
  }
});

ipcMain.handle('save-image-png', async (event, payload) => {
  try {
    if (!payload || typeof payload !== 'object') {
      return { ok: false, error: 'Nieprawidlowy obraz PNG.' };
    }
    const { filename } = payload;
    let base64Data = typeof payload.base64Data === 'string' ? payload.base64Data : '';
    if (base64Data.startsWith('data:image/png;base64,')) {
      base64Data = base64Data.slice('data:image/png;base64,'.length);
    }
    if (!base64Data || base64Data.length > 35 * 1024 * 1024 || !/^[A-Za-z0-9+/=]+$/.test(base64Data)) {
      return { ok: false, error: 'Nieprawidlowy obraz PNG.' };
    }
    const decoded = Buffer.from(base64Data, 'base64');
    if (decoded.length < 24 || decoded.length > 25 * 1024 * 1024) {
      return { ok: false, error: 'Nieprawidlowy rozmiar obrazu PNG.' };
    }
    const outDir = getOutputDir();
    const safeBase = sanitizeBaseName(filename);
    const fullPath = path.join(outDir, `${safeBase}.png`);
    fs.writeFileSync(fullPath, decoded);
    return { ok: true, path: fullPath };
  } catch (err) {
    return { ok: false, error: 'Blad zapisu zrzutu PNG.' };
  }
});

app.whenReady().then(async () => {
  powerSaveId = powerSaveBlocker.start('prevent-display-sleep');
  await checkAndApplyZipUpdates();
  createWindow();

  updateWatchTimer = setInterval(() => {
    checkAndApplyZipUpdates().catch(() => {});
  }, 4000);

  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  if (updateWatchTimer) { clearInterval(updateWatchTimer); updateWatchTimer = null; }
  if (powerSaveId !== null && powerSaveBlocker.isStarted(powerSaveId)) {
    powerSaveBlocker.stop(powerSaveId);
  }
  if (process.platform !== 'darwin') app.quit();
});
