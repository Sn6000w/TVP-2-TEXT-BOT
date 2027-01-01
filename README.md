<div align="center">

<img src="https://raw.githubusercontent.com/Sn6000w/TVP-2-TEXT-BOT/main/assets/banner.png" alt="TVP-2-TEXT-BOT — Sylwester Ticker Hunter PRO" width="100%"/>

<br/><br/>

<a href="https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest"><img src="https://raw.githubusercontent.com/Sn6000w/TVP-2-TEXT-BOT/main/assets/badges/version.png" alt="Wersja v1.3.0" height="32"/></a>
<a href="https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest"><img src="https://raw.githubusercontent.com/Sn6000w/TVP-2-TEXT-BOT/main/assets/badges/windows.png" alt="Windows 10 / 11" height="32"/></a>
<a href="https://www.electronjs.org/"><img src="https://raw.githubusercontent.com/Sn6000w/TVP-2-TEXT-BOT/main/assets/badges/electron.png" alt="Electron v32 + FFmpeg" height="32"/></a>
<a href="https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases"><img src="https://raw.githubusercontent.com/Sn6000w/TVP-2-TEXT-BOT/main/assets/badges/releases.png" alt="GitHub Releases" height="32"/></a>
<a href="LICENSE"><img src="https://raw.githubusercontent.com/Sn6000w/TVP-2-TEXT-BOT/main/assets/badges/license.png" alt="Licencja MIT" height="32"/></a>

<br/><br/>

**Automatyczny łowca pozdrowień z paska TVP2 (Sylwester z Dwójką / TVP VOD) dla Windows.**<br/>
Wykrywa dokładnie Twój wpis między złotymi logo `2`, zapisuje cały ekran w **MP4 (od 5 sekund przed wejściem)** i robi zrzut `.png` idealnie w chwili, gdy napis mija środek ekranu.

<br/>

<a href="https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest"><img src="https://raw.githubusercontent.com/Sn6000w/TVP-2-TEXT-BOT/main/assets/badges/download-btn.png" alt="Pobierz najnowszą wersję" height="48"/></a>

<br/>

[Lista zmian](CHANGELOG.md)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Wszystkie wydania](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Polityka bezpieczeństwa](SECURITY.md)
&nbsp;&nbsp;•&nbsp;&nbsp;
[Zgłoś problem](https://github.com/Sn6000w/TVP-2-TEXT-BOT/issues)

</div>

---

## Co potrafi aplikacja?

- **Gwarantowane nagrywanie całego ekranu w MP4 (Pre-Roll 5s wstecz)** — 2-slotowy bufor w pamięci RAM stale nagrywa cały ekran i automatycznie usuwa cudze wpisy. Po trafieniu Twojego tekstu zapisuje plik `.mp4` (natywna kaskada `H.264 + AAC/Opus` lub konwersja przez wbudowany **FFmpeg**) od **5 sekund przed wejściem logo `2`** prosto do folderu `Wideo\SylwesterTickerHunter`.
- **Zrzut ekranu idealnie na środku (`X = 50%`)** — po wykryciu Twojego wpisu lekki tracker 20 FPS śledzi parę złotych logo `[2]…[2]` w locie i zapisuje pełnoekranowy zrzut `.png` dokładnie wtedy, gdy środek napisu przejeżdża przez środek ekranu.
- **Hybryda 3-torowa (Lokalny OCR PL + Gemini 3.x AI)** — podgląd 12 FPS, 3-wątkowy Lokalny OCR PL (`Tesseract.js`) oraz niezależny tor Gemini Vision AI (`gemini-3.5-flash-lite` / `gemini-3.6-flash` / `gemini-3.8-flash`) działają równolegle bez przycięć. Adaptacyjne tempo i rotacja modeli omijają limity `HTTP 429` oraz chwilowe przeciążenia `HTTP 503`.
- **Precyzyjne granice `[2] … [2]` i zero fałszywych alarmów** — Auto-Lock odcina złote linie obramowania paska TVP2, a detektor 2D wykrywa wyłącznie prawdziwe złote logo `2`. Bot dopasowuje wyłącznie Twój cały wpis z weryfikacją imion i nazw miejscowości.
- **Małe i duże czcionki, polskie znaki (`ĄĆĘŁŃÓŚŹŻ`) i wykrzykniki (`!`)** — normalizacja pionowego gradientu TVP2 wiersz po wierszu, skalowanie małych okien aż do `5.5x`, pełna niezależność od wielkości liter (`DUŻE` = `małe`) oraz obsługa wykrzykników (`!`).
- **Własna lista fraz i import `.TXT`** — domyślna lista jest pusta; wpisujesz własne pozdrowienia lub przeciągasz plik `.txt` (UTF-8 / Windows-1250, 1 linia = 1 pełny SMS, komentarze `#` są automatycznie pomijane).
- **Wbudowany Auto-Updater (GitHub Releases + folder lokalny)** — sprawdza nowe wydania przez `HTTPS`, weryfikuje paczki pod kątem **ZIP-Slip**, aktualizuje wszystkie pliki projektu (w tym ikony i grafiki) i automatycznie usuwa stare `.zip`.
- **Prywatność i bezpieczeństwo** — opcjonalny klucz Gemini API jest szyfrowany lokalnie (**Windows DPAPI** w `.exe` / **AES-GCM 256-bit** w Localhost), wysyłany wyłącznie w nagłówku `x-goog-api-key` przez `HTTPS / TLS 1.2+` i nigdy nie trafia do repozytorium Git.

---

## Skrypty i narzędzia w paczce

| Plik | Funkcja | Co robi |
| :--- | :--- | :--- |
| `Uruchom_Teraz_Bez_Budowania.bat` | **Start na Localhost** | Uruchamia aplikację od razu bez instalacji Node.js (z zapisem MP4 i PNG) |
| `Zbuduj_EXE.bat` | **Budowa `.exe`** | Kompiluje samodzielny plik `SylwesterTickerHunterPRO.exe` z ikoną i FFmpeg |
| `Aktualizuj_Teraz.bat` | **Auto-Updater 1-klik** | Aktualizuje wszystkie pliki z GitHub Releases lub `Pobrane\TVP 2 Update` |
| `Opublikuj_Na_GitHub.bat` | **Publikacja GitHub** | Skanuje sekrety i wysyła kod (UTF-8 bez BOM) na repozytorium |
| `Wydaj_Nowa_Wersje_GitHub.bat` | **Nowe wydanie** | Podbija wersję w plikach i uruchamia automatyczny Release (`.exe` + `.zip`) |

**Obsługiwane źródła transmisji:** TVP VOD (Chrome, Edge, Opera, Firefox), cały ekran Windows 10/11, wbudowany Symulator TVP2 1:1.

---

## Jak zainstalować?

1. Pobierz najnowszą wersję ze strony **[Releases](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest)**:
   - gotowy plik **`SylwesterTickerHunterPRO.exe`** (zawiera wbudowany FFmpeg i ikonę — wystarczy uruchomić), **albo**
   - pełną paczkę **`SylwesterTickerHunterPRO-v1.3.0.zip`** (rozpakuj i uruchom **`Uruchom_Teraz_Bez_Budowania.bat`**).
2. Wpisz własne pozdrowienia w prawej kolumnie (lub przeciągnij plik `.txt`).
3. Kliknij **CAŁY EKRAN (TVP VOD – 1 klik)**, upewnij się, że żółta ramka obejmuje górny pasek TVP2, i naciśnij **START SKANOWANIA**.

> **Wymagania:** Windows 10 lub Windows 11. Do uruchomienia na Localhost nie jest wymagana instalacja Node.js ani dodatkowych programów. Opcjonalny tryb **HYBRYDA (Gemini AI)** wymaga własnego klucza z [Google AI Studio](https://aistudio.google.com/apikey).

---

## Nowe wersje i aktualizacje

- **Nowe wersje:** zawsze dostępne w zakładce **[Releases](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest)**. Kliknij **Auto-Update GitHub** w aplikacji albo uruchom **`Aktualizuj_Teraz.bat`** — pobierze najnowszą paczkę przez `HTTPS`, zweryfikuje archiwum (`ZIP-Slip`), zaktualizuje pliki i usunie stare archiwa `.zip`.
- **Aktualizacja offline:** wrzuć pobrany plik `.zip` do folderu `Pobrane\TVP 2 Update` — aplikacja zainstaluje go automatycznie i usunie zużyte archiwum.

<details>
<summary><b>Chcesz samodzielnie zbudować plik <code>.exe</code> na swoim komputerze?</b></summary>

<br/>

1. Zainstaluj bezpłatny **[Node.js LTS](https://nodejs.org/)** (v22 lub v24).
2. Rozpakuj paczkę i uruchom **`Zbuduj_EXE.bat`**.
3. Gotowy plik pojawi się w `dist\SylwesterTickerHunterPRO.exe` (lub w trybie zapasowym `dist\packaged\SylwesterTickerHunterPRO-win32-x64\SylwesterTickerHunterPRO.exe`).

</details>

---

## Najczęstsze pytania (FAQ)

<details>
<summary><b>Dlaczego antywirus czasem ostrzega przed niepodpisanym plikiem <code>.exe</code> lub <code>.bat</code>?</b></summary>

<br/>

Projekt jest **w 100% otwarty** — cały kod źródłowy (`app/index.html`, `main.js`, `server.ps1`, `updater.ps1`) można przejrzeć linijka po linijce. Ponieważ aplikacja jest darmowym projektem open-source bez płatnego certyfikatu podpisu cyfrowego (EV/OV Code Signing), Windows SmartScreen lub niektóre skanery heurystyczne mogą wyświetlić ostrzeżenie przed nieznanym wydawcą. W razie potrzeby możesz korzystać z wersji Localhost (`Uruchom_Teraz_Bez_Budowania.bat`) albo zbudować `.exe` samodzielnie z kodu źródłowego.

</details>

<details>
<summary><b>Czy aplikacja wysyła gdzieś moje dane lub nagrania?</b></summary>

<br/>

Nie. Wszystkie nagrania MP4, zrzuty ekranu PNG, lista fraz i ustawienia pozostają **wyłącznie lokalnie** na Twoim komputerze (`Wideo\SylwesterTickerHunter`). Opcjonalny klucz Gemini API jest szyfrowany przez **Windows DPAPI** (w `.exe`) lub **AES-GCM 256-bit** (w Localhost) i wysyłany wyłącznie w nagłówku `x-goog-api-key` przez `HTTPS / TLS 1.2+`. Połączenie z siecią służy wyłącznie do:
- pobrania modelu językowego Tesseract PL przy pierwszym uruchomieniu,
- sprawdzania nowych wersji w zakładce **GitHub Releases**,
- opcjonalnego odczytu paska przez Gemini Vision AI — **tylko jeśli sam wkleisz własny klucz API**.

</details>

---

## Licencja

Projekt udostępniany na licencji **[MIT](LICENSE)** — możesz go swobodnie używać, modyfikować i rozwijać.
