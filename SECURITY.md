# Polityka bezpieczeństwa (Security Policy)

Projekt **TVP-2-TEXT-BOT (Sylwester Ticker Hunter PRO)** jest aplikacją działającą w 100% lokalnie (bez zewnętrznej bazy danych i bez własnego serwera chmurowego), zaprojektowaną zgodnie z dobrymi praktykami bezpieczeństwa.

## Zastosowane zabezpieczenia

1. **Brak sekretów w kodzie i repozytorium Git:** kod nie zawiera żadnych kluczy API ani prywatnych list fraz. Skrypty `Opublikuj_Na_GitHub.bat`, `Wydaj_Nowa_Wersje_GitHub.bat` oraz **GitHub Actions** automatycznie skanują repozytorium pod kątem potencjalnych wycieków kluczy przed każdym wydaniem.
2. **Szyfrowanie i ochrona klucza Gemini API użytkownika:**
   - Każdy użytkownik wpisuje własny klucz Google Gemini API.
   - W wersji `.EXE` klucz jest szyfrowany natywnie przez system Windows (**DPAPI / Electron `safeStorage`**).
   - W trybie Localhost klucz jest szyfrowany lokalnie przez **Web Crypto API (AES-GCM 256-bit)**.
   - Klucz jest przesyłany do API Google wyłącznie w nagłówku HTTPS **`x-goog-api-key`** (nigdy w URL `?key=...`) i automatycznie maskowany w logach oraz komunikatach błędów.
3. **Ochrona lokalnego serwera (`server.ps1`):**
   - Nasłuch wyłącznie na interfejsie lokalnym `127.0.0.1` (z wyborem wolnego portu w zakresie `8765–8785`).
   - Per-sesyjny kryptograficzny token **CSRF/Auth (`X-STH-Token`)**, ścisła walidacja nagłówków `Host` i `Origin` (brak wildcard CORS `*`) oraz **Rate Limiting**.
   - Limity rozmiaru podczas strumieniowego zapisu (także dla chunked transfer bez `Content-Length`): maks. 600 MB wideo, 25 MB PNG, 4 KB JSON konfiguracji.
   - Atomowy zapis zrzutów PNG oraz ścisła walidacja prefiksu ścieżki z separatorem katalogu (`\`).
4. **Nagłówki bezpieczeństwa i tryb produkcyjny:**
   - Polityka **Content-Security-Policy (CSP)**, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Cross-Origin-Resource-Policy: same-origin` oraz `Permissions-Policy`.
   - W wersji produkcyjnej `.EXE` zablokowane są DevTools, nawigacja oraz wyskakujące okna do obcych URL-i.
5. **Walidacja wejścia, czysty DOM i ochrona przed ZIP-Slip:**
   - Dane użytkownika i treści z paska są renderowane wyłącznie przez bezpieczne API DOM (`textContent`).
   - Import `.txt` jest ograniczony do rozszerzenia `.txt`, maks. **2 MB**, 5000 linii i 300 znaków w linii (linie komentarzy `#` są pomijane).
   - Auto-Updater (`updater.ps1`, `server.ps1`, `main.js`) weryfikuje każdą ścieżkę w `.zip` przed wypakowaniem (ochrona **ZIP-Slip** z kontrolą segmentów `..` i separatora katalogu), wymusza **HTTPS**, dozwolone hosty GitHub, poprawność pliku `index.html` aplikacji oraz atomowe pobieranie (`.part` → `.zip`).
6. **Skanowanie zależności i integralności w CI:** **GitHub Actions** uruchamia skan sekretów, walidację `package.json` (JSON bez UTF-8 BOM), `node --check`, parser PowerShell, `npm audit --omit=dev --audit-level=high` oraz **Dependabot** (`npm` + `github-actions`).

## Zgłaszanie podatności

Jeśli wykryjesz problem bezpieczeństwa, otwórz prywatne zgłoszenie lub **Issue** bez podawania kluczy API i danych osobowych w zakładce [Issues](https://github.com/Sn6000w/TVP-2-TEXT-BOT/issues).
