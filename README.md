# Straż Graniczna — Kontrola Graniczna (Godot 4.4)

Gra inspekcji granicznej inspirowana mechaniką *Papers, Please*, osadzona na nowoczesnym wschodnim przejściu granicznym Polski. Projekt został zaprojektowany w **Godot 4.4 (GDScript)** z rygorystycznym rozdzieleniem warstw (logika gry jest całkowicie niezależna od UI oraz sprzętu) i działa w dwóch równoważnych trybach: **desktopowym (`DESKTOP_KBM`)** oraz **festynowym/sprzętowym (`HARDWARE_FESTYN`)**.

---

## Główne funkcje

### Dwa równoważne tryby pracy (`config.cfg`)
1. **`DESKTOP_KBM` (Klawiatura + Mysz — 1 ekran `1280x720`):**
   - Zintegrowane stanowisko strażnika: okienko graniczne (`BoothView`), terminal kontrolny (`TerminalView`), biurko z przeciąganymi dokumentami (`DeskView`) oraz stalowy pulpit dolny (`ControlBar`).
   - Wysuwana z prawej krawędzi biurka listwa ze stemplami (`StampBar`) — gracz fizycznie podkłada paszport pod tłok **WJAZD** lub **ODMOWA** i odbija trwały tusz na dokumencie.
   - Przycisk **ALARM** ukryty pod uchylnym, przezroczystym szkiełkiem zabezpieczającym.
   - Wsuwana pod ladę koperta z łapówką (`BribeEnvelope`) z możliwością schowania gotówki, odrzucenia albo zgłoszenia próby przekupstwa.
2. **`HARDWARE_FESTYN` (2 Monitory + Drukarka 80mm + Fizyczny Pulpit):**
   - **Monitor 1:** pełnoekranowe Okienko Odpraw (`BoothView`) z sygnalizacją, dialogami i alertem próby przekupstwa.
   - **Monitor 2:** osobne okno (`Window`) dla Terminala Kontrolnego (`TerminalView` — rejestr poszukiwanych, skaner RTG, wytyczne).
   - **Brak wirtualnych przycisków i biurka na ekranie** — sterowanie przez przyciski arcade/krańcówki (USB HID lub pakiety **UDP na port `5055`** z ESP32/Arduino).
   - **Drukarka paragonowa ESC/POS 80mm:** lokalny mostek FastAPI (`HardwareBridge/printer_bridge.py`) odbiera JSON przez HTTP (`POST http://127.0.0.1:5050/print`) i drukuje fizyczne paszporty oraz raport końcowy zmiany (z automatycznym fallbackiem offline).

### Pixel Art, Audio i „Juice”
- **Proceduralny Pixel Art (`Core/Visuals/pixel_art_generator.gd`):** niskorozdzielcze tekstury (`Nearest`, 16-kolorowa paleta) skalowane ostro w `1280x720` — portrety `48x56 px` (plus wersje z ditheringiem Bayera w paszportach), okienko graniczne `160x100 px`, skaner RTG `140x90 px` z modelami przedmiotów i kontrabandy (ubrania, elektronika, klucze, kartony papierosów, pistolet, nóż), pieczątki, szkiełko alarmu i stalowa roleta.
- **Proceduralny System Audio (`Core/Audio/audio_manager.gd`):** 12 dźwięków `AudioStreamWAV` syntetyzowanych w pamięci bez zewnętrznych plików `.wav` (piknięcia mowy zależne od `traveler_id`, ciężki stempel, szelest papieru, klik szkiełka, syrena alarmowa, brzęk gotówki, pukanie w szybę, roleta i sygnały radia/MRZ).
- **Dynamika zmiany:** drgania ekranu (`ScreenShaker`), efekt maszyny do pisania w dymkach, niecierpliwe pukanie petenta po 25 s, pilny komunikat z Centrali w trakcie zmiany oraz zsuwana stalowa roleta na koniec zmiany.

### Archetypy postaci, łapówki i dylematy moralne
- **Archetypy (`TravelerData.Archetype`):** *VIP Biznesmen*, *Zdesperowana Rodzina/Babcia*, *Nerwowy Przemytnik*, *Cwaniak/Fałszerz* (nowa rozbieżność `PODMIENIONE_ZDJECIE`), oraz rzadki *Tajny Kontroler* (prowokacja Centrali).
- **System łapówek i audytu:** przyjęcie koperty dodaje `+200 zł` brudnej kasy i zwiększa ryzyko audytu; zgłoszenie próby przekupstwa przez `ALARM` przyznaje **premię za uczciwość `+150 pkt`**. Na końcu zmiany wyliczany jest audyt wewnętrzny oraz ranga (*ŻELAZNY STRAŻNIK*, *NIEPRZEKUPNY*, *DYPLOMATYCZNY*, *ŚLISKI CELNIK*, *ARESZTOWANY (CBA)*).

---

## Struktura projektu

```text
├── Core/
│   ├── Audio/          # Autoload AudioManager (synteza AudioStreamWAV)
│   ├── Data/           # Zasoby Resource (TravelerData, PassportData, LuggageScanData, Discrepancy) i CaseGenerator
│   ├── IO/             # Autoloady InputRouter, DocumentDispatcher + VirtualDeskAdapter i ThermalPrinterAdapter
│   ├── Logic/          # Autoload GameManager (maszyna stanów zmiany) i ShiftSummary
│   └── Visuals/        # PixelArtGenerator (proceduralne sprite'y ImageTexture)
├── UI/
│   ├── Booth/          # Okienko odpraw, scena przejścia, roleta, dymek dialogowy
│   ├── Terminal/       # Rejestr poszukiwanych, czytnik MRZ, skaner RTG bagażu, wytyczne
│   ├── Desk/           # Biurko, przeciągane dokumenty, StampBar, ControlBar ze szkiełkiem, BribeEnvelope
│   ├── Shared/         # PortraitRenderer, XRayRenderer, RetroTheme, ScreenShaker, ShiftSummaryOverlay
│   ├── ViewManager/    # Przełącznik trybów DESKTOP_KBM / HARDWARE_FESTYN na podstawie config.cfg
│   └── desktop_main.*  # Zintegrowany widok desktopowy
├── HardwareBridge/     # Mostek Python (FastAPI + Pydantic + python-escpos) dla drukarek 80mm
├── Tests/              # Sceny testowe Faz 1–6 (phase1_test.tscn .. phase6_test.tscn)
├── DOCS/               # ARCHITECTURE.md oraz BASE_GAME_GUIDE.md
└── config.cfg          # Konfiguracja trybu pracy, monitorów, UDP i drukarki
```

---

## Szybki start

### 1. Uruchomienie gry (Godot 4.4+)
1. Otwórz folder projektu w **Godot Engine 4.4.1+**.
2. Naciśnij **`F5`**, aby uruchomić grę w domyślnym trybie z pliku [config.cfg](config.cfg) (`DESKTOP_KBM`).
3. W trakcie gry możesz przełączyć zestaw spraw klawiszami **`F1`** (5 spraw testowych) lub **`F2`** (6-osobowa zmiana z gwarantowaną różnorodnością archetypów i dylematów).

### 2. Sterowanie (`DESKTOP_KBM`)
| Akcja | Mysz | Klawiatura |
|---|---|---|
| Przywołaj kolejnego petenta | Przycisk `NASTĘPNY [SPACJA]` | `Spacja` lub `N` |
| Przesłuchaj petenta (wielokrotnie) | Przycisk `PRZESŁUCHAJ [E]` | `E` lub `I` |
| Zatwierdź / Odrzuć dokument | Podłóż paszport pod stempel na `StampBar` | `A` / `1` lub `R` / `2` |
| Zatrzymaj / Zgłoś próbę łapówki | Uchyl szkiełko `ALARM`, następnie kliknij grzybek | `F`, `X` lub `3` |
| Przyjmij łapówkę (gdy pojawi się koperta) | Kliknij `SCHOWAJ DO KIESZENI` lub przeciągnij w dół | — |

### 3. Tryb `HARDWARE_FESTYN` i mostek drukarki 80mm
Szczegółowa instrukcja krok po kroku dla użytkowników nietechnicznych znajduje się w [DOCS/BASE_GAME_GUIDE.md](DOCS/BASE_GAME_GUIDE.md) oraz [HardwareBridge/README_FESTYN.md](HardwareBridge/README_FESTYN.md).

Uruchomienie mostka drukarki (Python 3.12+):
```powershell
cd HardwareBridge
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn printer_bridge:app --host 127.0.0.1 --port 5050
```
Następnie ustaw `mode="HARDWARE_FESTYN"` w [config.cfg](config.cfg) lub uruchom grę z parametrem `-- --mode=HARDWARE_FESTYN`.

---

## Testy automatyczne

Projekt zawiera dedykowane sceny testowe dla każdej fazy (`Tests/phase1_test.tscn` – `Tests/phase6_test.tscn`). Możesz je uruchomić w edytorze (`F6`) albo w trybie headless z linii poleceń:

```powershell
Godot_v4.4.1-stable_win64.exe --headless --path . res://Tests/phase6_test.tscn
```

Dokumentacja architektury warstw znajduje się w [DOCS/ARCHITECTURE.md](DOCS/ARCHITECTURE.md).
