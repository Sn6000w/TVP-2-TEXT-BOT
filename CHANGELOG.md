# Co nowego — TVP-2-TEXT-BOT

Lista zmian dla użytkowników aplikacji **Sylwester Ticker Hunter PRO**. Najnowszą wersję zawsze pobierzesz w zakładce **[Releases](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest)**.

---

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
