# Co nowego — TVP-2-TEXT-BOT

Lista zmian dla użytkowników aplikacji **Sylwester Ticker Hunter PRO**. Najnowszą wersję zawsze pobierzesz w zakładce **[Releases](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest)**.

---

## v1.3.5 — 2027-01-01
- **Oczyszczenie repozytorium i ciche automatyczne aktualizacje:**
  - Usunięto zbędne skrypty pomocnicze z repozytorium (`Opublikuj_Na_GitHub.bat`, `Wydaj_Nowa_Wersje_GitHub.bat`, `github_publish.ps1`, `Aktualizuj_Teraz.bat`, `updater.ps1`, `Zbuduj_EXE.bat`, `INSTRUKCJA.txt`) — w paczce zostają wyłącznie potrzebne pliki aplikacji i launcher `Uruchom_Teraz_Bez_Budowania.bat`.
  - Przełączono lokalny folder aktualizacji na **`Pobrane\TVP 2 #1 - Updates`** — bez automatycznego tworzenia dodatkowych podfolderów ani zbędnych katalogów.
  - Wdrożono **w pełni automatyczną aktualizację w tle** (sprawdzenie 3 s po starcie + co 15 min): nowe wydanie z GitHub Releases jest pobierane bezpośrednio do katalogu tymczasowego systemu (`os.tmpdir()` / `GetTempPath()`), weryfikowane (`ZIP-Slip`, rozmiar, wersja `>` obecna), instalowane w miejscu i usuwane natychmiast po aktualizacji.

## v1.3.0 — 2027-01-01
- **Pełny audyt kodu linijka po linijce i naprawa publikacji GitHub Releases (`.EXE` + `.ZIP`):**
  - Naprawiono główną przyczynę błędów GitHub Actions: skrypty `github_publish.ps1`, `server.ps1` i `updater.ps1` zapisywały `package.json` z nagłówkiem **UTF-8 BOM (`EF BB BF`)** przez `Set-Content -Encoding UTF8` (PowerShell 5.1), co zatrzymywało `app-builder.exe` błędem `readObjectStart`. Wszystkie zapisy używają teraz czystego UTF-8 bez BOM (`UTF8Encoding($false)`).
  - Naprawiono `.gitignore`: reguła `*.png` blokowała wysyłanie `assets/banner.png`, `assets/badges/*.png` i ikon do repozytorium GitHub.
  - Naprawiono fałszywy fallback `@electron/packager` w `.github/workflows/build-windows.yml` oraz `Zbuduj_EXE.bat` (wcześniej tylko sprawdzał folder bez wywołania packagera) i dodano pełną walidację CI (bez BOM, `node --check`, parser PowerShell, `npm audit --omit=dev`, akcje GitHub `@v7` na Node 24).
  - Zaktualizowano **Gemini Vision AI** do aktualnych modeli **`gemini-3.5-flash-lite`**, **`gemini-3.6-flash`**, **`gemini-3.8-flash`** (usunięto wyłączone `gemini-2.0-flash-lite` / `gemini-2.0-flash` oraz przestarzałe domyślne `gemini-2.5-flash`), dodano obsługę `thinkingLevel: "low"`, bezpieczne filtrowanie części `thought: true`, zwiększony limit `maxOutputTokens: 512`, sanityzację błędów w statusie oraz automatyczną migrację starych ustawień modelu.
  - Naprawiono zapis zrzutów PNG na Localhost: zastąpiono `fetch('data:image/png;base64,...')` (blokowany przez `connect-src` w CSP!) funkcją `dataUrlToBlob()` oraz odseparowano błędy PNG od wideo (koniec z podwójnym pobieraniem).
  - Naprawiono krytyczny błąd fallbacku FFmpeg w `server.ps1`: usunięto przedwczesne kasowanie `$tmpPath` przed `Move-Item` przy nieudanym kodzie wyjścia FFmpeg.
  - Wzmocniono bezpieczeństwo: poprawiona literówka `127.4.1.1` → `127.0.0.1` w `SECURITY.md`, separator `\` w walidacjach prefiksu ścieżki (`StartsWith`), kontrola rozmiaru dla chunked stream w `server.ps1`, limit 4 KB dla `/api/github-repo`, atomowe pobieranie `.part` → `.zip` i weryfikacja `index.html` w `updater.ps1`, obsługa aktualizacji `.png`/`.ico` oraz `release-assets.githubusercontent.com` / `codeload.github.com` w `main.js`.
  - Poprawiono drobne błędy UI i logiki: pomijanie linii komentarzy `#` przy imporcie `.txt`, wielokrotna zamiana `0`→`o` / `1`→`i` między literami w `normalizeText()`, czyszczenie `extraMr.onerror` i `recBadge`, reużycie buforowych canvasów w `captureAndSplitRoi()`, bezpieczne `replaceChildren()`/`textContent`, zachowanie pustego repozytorium GitHub oraz spójna numeracja **`v1.0.0 → v1.3.0`** we wszystkich wydaniach i plikach.
- **Nowa ikona i oprawa wizualna repozytorium (styl YT-Nexus-Hub):**
  - Wygenerowano nową ikonę aplikacji (`assets/icon.png`, `assets/tvp2_bot.ico`, `build/icon.ico` — 7 rozmiarów `256→16`), baner `assets/banner.png` (`2560×720`), zestaw Retina badge'y (`assets/badges/*.png`), gradientowy przycisk pobierania `download-btn.png` oraz `version.json`.
  - Podpięto ikonę do pliku `.EXE` (`electron-builder`), okna aplikacji (`BrowserWindow`), faviconu Localhost (`/favicon.ico`) oraz `<link rel="icon">`.

## v1.2.5 — 2026-12-31
- Korekta `README.md` (tymczasowe badge'e `shields.io` przed odblokowaniem plików `.png` w `.gitignore`).
- Uproszczenie skryptów `package.json`, `Zbuduj_EXE.bat` oraz `.github/workflows/build-windows.yml` (usunięcie wpisu `build-fallback` i bezpośredniego wywołania `electron-packager`, które zostało w pełni naprawione w `v1.3.0`).
- Ujednolicenie numeracji plików i notatki `CHANGELOG.md` w wydaniu `v1.2.5`.

## v1.2.0 — 2026-12-31
- Dodanie pliku **`CHANGELOG.md`** do repozytorium i paczki wydania.
- Nowa struktura **`README.md`** wzorowana na nowoczesnych projektach open-source: baner repozytorium, badge'e w `assets/badges/*.png`, przycisk pobierania, tabela narzędzi, sekcje FAQ oraz instrukcja instalacji.
- Uporządkowanie opisu i kroków w `.github/workflows/build-windows.yml`.

## v1.1.5 — 2026-12-31
- Rozbudowa potoku budowania Windows `.exe` w `.github/workflows/build-windows.yml` o 3-stopniową procedurę kompilacji, zmienne `WIN_CSC_LINK` i `DEBUG: 'electron-builder'` oraz czytelniejsze łamanie linii w poleceniach shell.
- Aktualizacja `Zbuduj_EXE.bat` i `package.json` pod rozszerzony proces pakowania.

## v1.1.0 — 2026-12-31
- Naprawione uruchamianie **FFmpeg** w `server.ps1` dla ścieżek Windows zawierających spacje (bezpośrednie wywołanie `& $script:FfmpegPath @argsList`) oraz dodany limit rozmiaru pliku wideo (600 MB).
- Dynamiczny odczyt wersji z `package.json` w `server.ps1` oraz bezpieczniejsze nadpisywanie pliku aktualizacji w `main.js` (`fs.renameSync` z fallbackiem `copyFileSync`).
- Automatyczne podbijanie wersji w `app/index.html` przez `github_publish.ps1`.
- Audyt `app/index.html`: śledzenie aktywnych trackerów środka ekranu (`activeCenterTrackers`), migracja ustawień `localStorage` (`sth_pro_settings`), ograniczenie zbędnych zrzutów PNG dla cudzych napisów (`couldPotentiallyMatchAnyPhrase`) oraz współdzielenie klatki w trybie HYBRYDA.

## v1.0.5 — 2026-12-31
- Poprawka publikacji wydań w `.github/workflows/build-windows.yml`: jawne przekazanie `--repo "${{ github.repository }}"` we wszystkich komendach `gh release view/upload/create` oraz dodanie `shell: pwsh` przy dołączaniu `.exe`.
- Uproszczenie pól `build` w `package.json` (usunięcie zbędnego `publish: null`).

## v1.0.0 — 2026-12-31
- Pierwsze publiczne wydanie **TVP-2-TEXT-BOT (Sylwester Ticker Hunter PRO)**:
  - Nagrywanie całego ekranu w **MP4** z 2-slotowym buforem **Pre-Roll 5 s** (natywna kaskada `H.264 + AAC/Opus` lub konwersja przez wbudowany FFmpeg).
  - Zrzut ekranu `.png` idealnie na środku (`X = 50%`) dzięki trackerowi złotych logo `[2]…[2]` 20 FPS.
  - Hybryda 3-torowa: podgląd 12 FPS, 3-wątkowy **Lokalny OCR PL** (`Tesseract.js`) oraz niezależny tor **Gemini Vision AI** z rotacją modeli i adaptacyjnym tempem.
  - Obsługa małych czcionek, pełnych polskich znaków (`ĄĆĘŁŃÓŚŹŻ`), wykrzykników (`!`), dopasowania `DUŻE = małe` oraz importu/eksportu list `.txt` (UTF-8 / Windows-1250).
  - Szyfrowanie klucza Gemini (Windows DPAPI w `.exe` / AES-GCM 256-bit w Localhost), token CSRF (`X-STH-Token`), Rate Limit, ścisłe CSP, ochrona ZIP-Slip, Auto-Updater (GitHub Releases + `Pobrane\TVP 2 Update`), wbudowany Symulator TVP2 1:1 oraz skrypty `Uruchom_Teraz_Bez_Budowania.bat`, `Zbuduj_EXE.bat`, `Aktualizuj_Teraz.bat`, `Opublikuj_Na_GitHub.bat` i `Wydaj_Nowa_Wersje_GitHub.bat`.
