<div align="center">

# 🎆 TVP-2-TEXT-BOT

### Sylwester Ticker Hunter PRO `v1.2.5`

[![Wersja](https://img.shields.io/badge/Wersja-v1.2.5-16a34a?style=for-the-badge)](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest)
[![System](https://img.shields.io/badge/System-Windows%2010%20%2F%2011-2563eb?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest)
[![Silnik](https://img.shields.io/badge/Silnik-OCR%20PL%20%2B%20Gemini%20AI-7e22ce?style=for-the-badge)](https://github.com/Sn6000w/TVP-2-TEXT-BOT)
[![GitHub Releases](https://img.shields.io/badge/GitHub-Releases-d97706?style=for-the-badge&logo=github&logoColor=white)](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases)
[![Licencja](https://img.shields.io/badge/Licencja-MIT-0f766e?style=for-the-badge)](LICENSE)

**Automatyczny łowca pozdrowień z paska TVP2 (Sylwester z Dwójką / TVP VOD) dla Windows.**<br/>
Wykrywa dokładnie Twój wpis między złotymi logo `2`, zapisuje cały ekran w **MP4 (od 5 sekund przed wejściem)** i robi zrzut `.png` dokładnie w chwili, gdy napis mija środek ekranu.

<br/>

[![Pobierz najnowszą wersję](https://img.shields.io/badge/⬇️%20Pobierz%20najnowszą%20wersję-v1.2.5-16a34a?style=for-the-badge)](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest)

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

- **Gwarantowane nagrywanie całego ekranu w MP4 (Pre-Roll 5s wstecz)** — 2-slotowy bufor w pamięci RAM stale nagrywa cały ekran i automatycznie kasuje cudze wpisy. Po trafieniu Twojego tekstu zapisuje plik `.mp4` (natywna kaskada `H.264 + AAC/Opus` lub konwersja przez wbudowany **FFmpeg**) od **5 sekund przed wejściem logo `2`** prosto do folderu `Wideo\SylwesterTickerHunter`.
- **Zrzut ekranu idealnie na środku (`X = 50%`)** — po wykryciu Twojego wpisu lekki tracker 20 FPS śledzi parę złotych logo `[2]…[2]` w locie i zapisuje pełnoekranowy zrzut `.png` dokładnie wtedy, gdy środek napisu przejeżdża przez środek ekranu.
- **Hybryda 3-torowa (Lokalny OCR PL + Multi-Model Gemini AI)** — podgląd 12 FPS, 3-wątkowy Lokalny OCR PL (`Tesseract.js`) oraz niezależny tor Gemini Vision AI działają równolegle bez przycięć. Pula modeli Gemini z priorytetem dla modeli Lite i adaptacyjnym tempem automatycznie omija limity `HTTP 429` oraz przeciążenia `HTTP 503`.
- **Precyzyjne granice `[2] … [2]` i zero fałszywych alarmów** — Auto-Lock automatycznie odcina złote linie obramowania paska TVP2, a detektor 2D wykrywa wyłącznie prawdziwe złote logo `2`. Bot dopasowuje wyłącznie Twój cały wpis z weryfikacją imion i nazw miejscowości.
- **Małe i duże czcionki, polskie znaki (`ĄĆĘŁŃÓŚŹŻ`) i wykrzykniki (`!`)** — normalizacja pionowego gradientu TVP2 wiersz po wierszu, skalowanie małych okien aż do `5.5x`, pełna niezależność od wielkości liter (`DUŻE` = `małe`) oraz obsługa wykrzykników (`!`).
- **Własna lista fraz i import `.TXT`** — domyślna lista jest pusta; wpisujesz własne pozdrowienia lub przeciągasz plik `.txt` (UTF-8 / Windows-1250, 1 linia = 1 pełny SMS).
- **Wbudowany Auto-Updater (GitHub Releases + folder lokalny)** — sprawdza nowe wydania przez `HTTPS`, weryfikuje paczki pod kątem **ZIP-Slip**, aktualizuje wszystkie pliki projektu i automatycznie usuwa stare `.zip`.
- **Prywatność i bezpieczeństwo** — opcjonalny klucz Gemini API jest szyfrowany lokalnie (**Windows DPAPI** w `.exe` / **AES-GCM 256-bit** w Localhost), wysyłany wyłącznie w nagłówku `x-goog-api-key` przez `HTTPS / TLS 1.2+` i nigdy nie trafia do repozytorium Git.

---

## Skrypty i narzędzia w paczce

| Plik | Funkcja | Co robi |
| :--- | :--- | :--- |
| `Uruchom_Teraz_Bez_Budowania.bat` | **Start na Localhost** | Uruchamia aplikację od razu bez instalacji Node.js (z zapisem MP4 i PNG) |
| `Zbuduj_EXE.bat` | **Budowa `.exe`** | Kompiluje samodzielny plik `SylwesterTickerHunterPRO.exe` z FFmpeg |
| `Aktualizuj_Teraz.bat` | **Auto-Updater 1-klik** | Aktualizuje wszystkie pliki z GitHub Releases lub `Pobrane\TVP 2 Update` |
| `Opublikuj_Na_GitHub.bat` | **Publikacja GitHub** | Skanuje sekrety i wysyła kod na repozytorium |
| `Wydaj_Nowa_Wersje_GitHub.bat` | **Nowe wydanie** | Podbija wersję i uruchamia automatyczny Release (`.exe` + `.zip`) |

**Obsługiwane źródła transmisji:** TVP VOD (Chrome, Edge, Opera, Firefox), cały ekran Windows 10/11, wbudowany Symulator TVP2 1:1.

---

## Jak zainstalować?

1. Pobierz najnowszą wersję ze strony **[Releases](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest)**:
   - gotowy plik **`SylwesterTickerHunterPRO.exe`** (zawiera wbudowany FFmpeg — wystarczy uruchomić), **albo**
   - pełną paczkę **`SylwesterTickerHunterPRO-v1.2.5.zip`** (rozpakuj i uruchom **`Uruchom_Teraz_Bez_Budowania.bat`**).
2. Wpisz własne pozdrowienia w prawej kolumnie (lub przeciągnij plik `.txt`).
3. Kliknij **🖥️ CAŁY EKRAN (TVP VOD – 1 klik)**, upewnij się, że żółta ramka obejmuje górny pasek TVP2, i naciśnij **▶️ START SKANOWANIA**.

> **Wymagania:** Windows 10 lub Windows 11. Do uruchomienia na Localhost nie jest wymagana instalacja Node.js ani dodatkowych programów. Opcjonalny tryb **HYBRYDA (Gemini AI)** wymaga własnego darmowego klucza z [Google AI Studio](https://aistudio.google.com/apikey).

---

## Nowe wersje i aktualizacje

- **Nowe wersje:** zawsze dostępne w zakładce **[Releases](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest)**. Możesz kliknąć **☁️ Auto-Update GitHub** w aplikacji albo uruchomić **`Aktualizuj_Teraz.bat`** — pobierze najnowszą paczkę przez `HTTPS`, zaktualizuje wszystkie pliki i usunie stare archiwa `.zip`.
- **Aktualizacja offline:** wrzuć pobrany plik `.zip` do folderu `Pobrane\TVP 2 Update` — aplikacja zainstaluje go sama w 4 sekundy i usunie zużyte archiwum.

<details>
<summary><b>Chcesz samodzielnie zbudować plik <code>.exe</code> na swoim komputerze?</b></summary>

<br/>

1. Zainstaluj bezpłatny **[Node.js LTS](https://nodejs.org/)** (v20 lub v22).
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
