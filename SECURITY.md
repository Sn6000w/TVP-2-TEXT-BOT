# 🔒 Polityka Bezpieczeństwa (Security Policy)

Projekt **Sylwester Ticker Hunter PRO** jest aplikacją w 100% lokalną (bez zewnętrznej bazy danych i bez własnego serwera chmurowego), zaprojektowaną zgodnie z dobrymi praktykami bezpieczeństwa przed publikacją na GitHubie:

## Zastosowane zabezpieczenia
1. **Brak sekretów w kodzie i Git:** repozytorium nie zawiera żadnych kluczy API ani prywatnych fraz. Skrypty `Opublikuj_Na_GitHub.bat`, `Wydaj_Nowa_Wersje_GitHub.bat` oraz **GitHub Actions** automatycznie skanują kod pod kątem wycieków kluczy przed każdym wydaniem.
2. **Ukrywanie i szyfrowanie klucza API użytkownika:**
   * Każdy użytkownik wpisuje własny klucz Google Gemini API.
   * W wersji `.EXE` klucz jest szyfrowany natywnie przez system Windows (**DPAPI / Electron `safeStorage`**).
   * W trybie Localhost klucz jest szyfrowany lokalnie przez **Web Crypto API (AES-GCM 256-bit)**.
   * Klucz jest przesyłany do API Google wyłącznie przez szyfrowany nagłówek HTTPS **`x-goog-api-key`** (nigdy w URL `?key=...`) i automatycznie maskowany w logach błędów.
3. **Ochrona serwera Localhost (`server.ps1`):**
   * Nasłuch wyłącznie na interfejsie lokalnym `127.4.0.1`.
   * Per-sesyjny kryptograficzny token **CSRF/Auth (`X-STH-Token`)** + ścisła walidacja `Host` i `Origin` (brak wildcard CORS `*`) + **Rate Limiting**.
4. **Nagłówki bezpieczeństwa i tryb produkcyjny:**
   * Ścisła polityka **Content-Security-Policy (CSP)**, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Permissions-Policy`.
   * W wersji produkcyjnej `.EXE` zablokowane są DevTools oraz nawigacja i wyskakujące okna do obcych URL-i.
5. **Walidacja wejścia, zero XSS i ochrona przed ZIP-Slip:**
   * Cały interfejs renderuje dane użytkownika przez bezpieczne API DOM (`textContent`).
   * Import `.txt` jest ograniczony do `.txt`, maks. **2 MB**, 5000 linii i 300 znaków w linii.
   * Auto-Updater (`Aktualizuj_Teraz.bat`, `server.ps1`, `main.js`) weryfikuje każdą ścieżkę w `.zip` przed wypakowaniem (ochrona **ZIP-Slip**), wymusza **HTTPS** oraz dozwolone hosty GitHub.
6. **Skanowanie zależności:** `npm audit` w GitHub Actions oraz **Dependabot**.
