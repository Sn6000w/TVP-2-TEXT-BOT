# 🎆 TVP-2-TEXT-BOT — Sylwester Ticker Hunter PRO (v1.1.5)

Automatyczny łowca napisów z paska TVP2 (Sylwester z Dwójką / TVP VOD), nagrywający cały ekran w **prawdziwym MP4 (Pre-Roll 5s wstecz)**, robiący **zrzut `.png` idealnie na środku ekranu (`X = 50%`)**, obsługujący małe i duże czcionki, polskie znaki (**ĄĆĘŁŃÓŚŹŻ**), wykrzykniki (**`!`**), wielkość liter (**`DUŻE` = `małe`**) oraz hybrydę **Lokalny OCR PL + Multi-Model Gemini AI (odporny na 429 i 503)**.

[![Latest Release](https://img.shields.io/github/v/release/Sn6000w/TVP-2-TEXT-BOT?label=Pobierz%20najnowsz%C4%85%20wersj%C4%99&color=22c55e)](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest)
[![Build Status](https://img.shields.io/github/actions/workflow/status/Sn6000w/TVP-2-TEXT-BOT/build-windows.yml?label=Build%20EXE)](https://github.com/Sn6000w/TVP-2-TEXT-BOT/actions)
![Platform](https://img.shields.io/badge/Platform-Windows%2010%2F11-0078D6?logo=windows)
![License](https://img.shields.io/badge/License-MIT-facc15)

---

## ⬇️ Pobieranie gotowej wersji

Wejdź w zakładkę [**Releases**](https://github.com/Sn6000w/TVP-2-TEXT-BOT/releases/latest), aby pobrać:
* **`SylwesterTickerHunterPRO.exe`** — gotowa aplikacja na Windows (z wbudowanym FFmpeg MP4),
* **`SylwesterTickerHunterPRO-v1.1.5.zip`** — pełny pakiet źródłowy + uruchamianie Localhost.

---

## ✨ Najważniejsze funkcje

* **🎬 Gwarantowane nagrywanie w MP4 + zrzut na środku ekranu (`X = 50%`):**
  * Natywna kaskada profili MP4 (`H.264+AAC`, `H.264+Opus`, `VP9+Opus`) oraz zapis przez lokalny serwer / `.exe` z konwersją **FFmpeg do H.264/AAC `.mp4`** i przycięciem dokładnie od **-5s przed wejściem logo `2`** prosto do `Wideo\SylwesterTickerHunter`.
  * Tracker 20 FPS śledzi złote logo `[2]…[2]` w locie i zapisuje zrzut `.png` w dokładnym momencie, gdy środek Twojego tekstu mija `50%` ekranu.
* **🚀 Hybryda 3-torowa odporna na 429 i 503:**
  * **Podgląd 12 FPS** + **3-wątkowy Lokalny OCR PL** (skalowanie małych czcionek do `5.5x`, polskie znaki `ĄĆĘŁŃÓŚŹŻ`, wykrzykniki `!`, pełne `DUŻE = małe`) + **niezależny tor Gemini Vision AI** (pula wielomodelowa z priorytetem Lite, indywidualnym tempem per-model i cichą rotacją przy `503`).
  * Każdy użytkownik wpisuje własny klucz z [Google AI Studio](https://aistudio.google.com/apikey) i własną listę fraz (domyślnie pusta).
* **🔄 Pełny Auto-Updater (każdy plik projektu) + automatyczne GitHub Releases:**
  * Kliknij **`Aktualizuj_Teraz.bat`** (lub **☁️ Auto-Update GitHub** w aplikacji), aby automatycznie pobrać nowe wydanie z `Sn6000w/TVP-2-TEXT-BOT`, zaktualizować **każdy plik** (`README.md`, kod, `.bat`, `.ps1`, workflows) z ochroną **ZIP-Slip** i usunąć stare `.zip`.
* **🔒 Wzmocnione bezpieczeństwo:** szyfrowanie klucza API (Windows DPAPI / AES-GCM), nagłówek `x-goog-api-key`, token CSRF, Rate Limit, nagłówki CSP, zero XSS i skan sekretów (szczegóły w [`SECURITY.md`](SECURITY.md)).

---

## 🛠️ Skrypty `.bat` (Windows)

| Plik | Zastosowanie |
|---|---|
| **`Uruchom_Teraz_Bez_Budowania.bat`** | Natychmiastowy start na Localhost (z zapisem MP4 + wyśrodkowanego PNG). |
| **`Zbuduj_EXE.bat`** | Lokalna budowa `dist\SylwesterTickerHunterPRO.exe` (wymaga Node.js LTS). |
| **`Aktualizuj_Teraz.bat`** | Aktualizuje **każdy plik projektu** z `Pobrane\TVP 2 Update` lub z GitHub Releases (`Sn6000w/TVP-2-TEXT-BOT`) i usuwa stare `.zip`. |
| **`Opublikuj_Na_GitHub.bat`** | Pierwsze wysłanie na `Sn6000w/TVP-2-TEXT-BOT` (ze skanem sekretów i automatyczną obsługą niepustego repozytorium). |
| **`Wydaj_Nowa_Wersje_GitHub.bat`** | Podbija wersję i wypycha na `main` — GitHub Actions automatycznie buduje i publikuje `.exe` + pełny `.zip` w Releases! |

---

## 📄 Licencja
MIT — zobacz [`LICENSE`](LICENSE).
