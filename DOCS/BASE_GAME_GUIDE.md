# Przewodnik użytkownika — Straż Graniczna (Base Game)

Ten dokument opisuje obecną, działającą wersję bazową gry (**Base Game**): jak w nią grać, jak działają dwa tryby pracy (**Klawiatura + Mysz** oraz **Festyn / Hardware**) oraz jak krok po kroku zmieniać podstawowe ustawienia w pliku konfiguracyjnym — bez potrzeby znajomości programowania.

---

## 1. Na czym polega gra?

Wcielasz się w funkcjonariusza Straży Granicznej na wschodnim przejściu granicznym (data symulowanej zmiany to **`2026-12-05`**). Twoim zadaniem jest sprawna i bezbłędna kontrola podróżnych przychodzących z sąsiednich państw (`VOS`, `KRS`, `OST`).

### Co musisz sprawdzić przy każdym podróżnym?
1. **Twarz i tożsamość:** porównaj osobę stojącą za szybą okienka ze zdjęciem w paszporcie, jej imieniem, nazwiskiem i datą urodzenia.
2. **Paszport i wiza:**
   - Czy paszport jest ważny (data ważności musi być **równa lub późniejsza** niż `2026-12-05`).
   - Czy kod kraju to jeden z dozwolonych: `VOS`, `KRS`, `OST`.
   - Czy pieczęć zabezpieczająca w paszporcie ma poprawny kod: **`SG-EAST-2026`**.
   - Czy wiza pasuje do celu, o którym mówi podróżny:
     - `TURYSTYKA` → wiza `TURYSTYCZNA`
     - `TRANZYT` → wiza `TRANZYTOWA`
     - `PRACA` → wiza `PRACOWNICZA`
     - `ODWIEDZINY` → wiza `GOŚCINNA`
3. **Baza osób poszukiwanych (Terminal):** sprawdź czerwony lub zielony baner na pierwszej zakładce terminala (*Poszukiwani i Weryfikacja*). Możesz też wpisać numer dokumentu lub kliknąć **Czytnik MRZ**, aby szybko zweryfikować dane.
4. **Bagaż i skaner RTG (Terminal):** przejdź do zakładki *Skaner RTG Bagażu*:
   - Porównaj **wagę zmierzoną** z **wagą zadeklarowaną** (przycisk **Analizuj wagę** dodatkowo sprawdza zgodność).
   - Obejrzyj zawartość walizki na obrazie RTG:
     - **Pomarańczowy:** ubrania, rzeczy osobiste, ale też ukryte kartony papierosów w podwójnym dnie.
     - **Zielony:** elektronika (laptop, aparat).
     - **Niebieski / cyjan:** gęsty metal (klucze, narzędzia, ale też ukryty pistolet lub ostrze).

### Jakie masz 3 decyzje?
- **ACCEPT (Zatwierdź wjazd):** wszystko się zgadza, paszport ważny, osoba nie jest poszukiwana, bagaż czysty.
- **REJECT (Odmowa wjazdu):** paszport jest po terminie, zdjęcie nie pasuje do petenta, dane się nie zgadzają albo wiza nie pasuje do celu podróży.
- **ALARM (Zatrzymanie):** osoba figuruje na liście poszukiwanych, ma fałszywą pieczęć albo próbuje przemycić kontrabandę w bagażu.

**Punktacja:** `+100 pkt` za trafną decyzję, `-50 pkt` za pomyłkę. Na końcu zmiany wyświetla się podsumowanie i ocena służbowa.

---

## 2. Dwa równoważne tryby gry

Gra działa na tej samej logice, ale potrafi uruchomić się w jednym z dwóch układów — zależnie od tego, czy grasz przy biurku na jednym komputerze, czy obsługujesz stanowisko z dwoma ekranami i drukarką paragonową.

| Cecha | Tryb `DESKTOP_KBM` (Domyślny) | Tryb `HARDWARE_FESTYN` (Stanowiskowy) |
|---|---|---|
| **Liczba ekranów** | 1 okno (wszystko na jednym ekranie) | 2 osobne okna (Monitor 1: Okienko, Monitor 2: Terminal) |
| **Przyciski na ekranie** | Widoczne (dolny stalowy pulpit + pieczątki) | Ukryte (sterowanie fizycznymi przyciskami/klawiaturą) |
| **Dokumenty petenta** | Przeciągane kartki na wirtualnym biurku | Drukowane na papierze z drukarki termicznej 80mm |
| **Raport końcowy** | Okno podsumowania na ekranie | Okno na Monitorze 1 + wydruk paragonu 80mm |

---

## 3. Jak przełączać tryb gry? (Krok po kroku)

Wszystkie ustawienia znajdują się w jednym pliku tekstowym **`config.cfg`** w głównym folderze gry (`papiery/config.cfg`). Możesz go otworzyć zwykłym **Notatnikiem**.

### Opcja A: Ustawienie trybu „Klawiatura i Mysz” (`DESKTOP_KBM`)
1. Otwórz plik `config.cfg` w Notatniku.
2. W sekcji `[general]` znajdź linijkę zaczynającą się od `mode=` i ustaw:
   ```ini
   mode="DESKTOP_KBM"
   ```
3. Zapisz plik (`Ctrl + S`) i uruchom grę.

### Opcja B: Ustawienie trybu „Festyn / Hardware” (`HARDWARE_FESTYN`)
1. Otwórz plik `config.cfg` w Notatniku.
2. Zmień linijkę `mode=` na:
   ```ini
   mode="HARDWARE_FESTYN"
   ```
3. Jeśli masz podłączone **dwa monitory**, sprawdź numery ekranów w sekcji `[display]` (w Windows liczymy je od `0`, czyli pierwszy monitor to `0`, a drugi to `1`):
   ```ini
   booth_screen_index=0
   terminal_screen_index=1
   fullscreen_on_hardware=true
   ```
   > **Wskazówka:** Jeśli testujesz tryb `HARDWARE_FESTYN` na laptopie z tylko **jednym ekranem**, gra nie zepsuje się — po prostu otworzy okno Terminala jako drugie, osobne okienko obok głównego okna.
4. Zapisz plik (`Ctrl + S`) i uruchom grę.

### Opcja C: Szybkie uruchomienie innego trybu bez edycji pliku (dla zaawansowanych)
Możesz wymusić tryb przy starcie gry z linii poleceń (nadpisuje to na chwilę `config.cfg`):
- Tryb festynowy:
  ```powershell
  Godot_v4.4.1-stable_win64.exe --path "c:\Users\dawid\Documents\papiery" -- --mode=HARDWARE_FESTYN
  ```
- Tryb zwykły (klawiatura i mysz):
  ```powershell
  Godot_v4.4.1-stable_win64.exe --path "c:\Users\dawid\Documents\papiery" -- --mode=DESKTOP_KBM
  ```

---

## 4. Ściągawka ze sterowania

| Akcja w grze | Mysz (tylko `DESKTOP_KBM`) | Klawiatura (oba tryby) | Fizyczny kontroler / UDP |
|---|---|---|---|
| **Wezwij następnego petenta** | Przycisk `NASTĘPNY [SPACJA]` | `Spacja` lub `N` | `Start` / `RB` lub pakiet `"NEXT"` |
| **Przesłuchaj petenta** | Przycisk `PRZESŁUCHAJ [E]` | `E` lub `I` | `X` lub pakiet `"INTERROGATE"` |
| **Wpuść (ACCEPT)** | Przycisk `ACCEPT [A]` | `A` lub `1` | `A` lub pakiet `"ACCEPT"` |
| **Odmów (REJECT)** | Przycisk `REJECT [R]` | `R` lub `2` | `B` lub pakiet `"REJECT"` |
| **Zatrzymaj (ALARM)** | Przycisk `ALARM [F]` | `F`, `X` lub `3` | `Y` lub pakiet `"ALARM"` |
| **Nowa zmiana: 5 spraw testowych** | Przycisk w raporcie końcowym | `F1` | — |
| **Nowa zmiana: 6 spraw (Festyn)** | Przycisk w raporcie końcowym | `F2` | — |

> **Ważne podczas wpisywania numeru paszportu:** Kiedy klikniesz w pole tekstowe w terminalu, `Spacja` służy normalnie do pisania. Aby znów działała jako wezwanie kolejnego petenta, naciśnij `Enter` albo kliknij w dowolne miejsce poza polem wpisywania (np. na biurko lub szybę okienka).

---

## 5. Ściągawka pliku `config.cfg` (wszystkie opcje)

Poniżej znajduje się pełny opis każdej linijki w pliku [config.cfg](file:///c:/Users/dawid/Documents/papiery/config.cfg):

```ini
[general]
mode="DESKTOP_KBM"          ; "DESKTOP_KBM" (1 ekran + mysz) albo "HARDWARE_FESTYN" (2 ekrany + sprzęt)
shift_type="TEST_5"         ; "TEST_5" (5 stałych spraw pokazowych) albo "FESTYN_6" (6 losowych spraw)
shift_duration_sec=240.0    ; Czas trwania jednej zmiany w sekundach (240.0 = 4 minuty; 0.0 = bez limitu czasu)

[display]
booth_screen_index=0        ; Numer monitora dla Okienka Odpraw (0 = pierwszy ekran)
terminal_screen_index=1     ; Numer monitora dla Terminala (1 = drugi ekran)
fullscreen_on_hardware=true ; true = pełny ekran w trybie HARDWARE_FESTYN, false = tryb okienkowy

[hardware]
udp_enabled=true            ; true = gra nasłuchuje na sygnały ze sterownika (ESP32/Arduino)
udp_port=5055               ; Numer portu UDP dla przycisków fizycznych
printer_endpoint="http://127.0.0.1:5050/print" ; Adres lokalnego programu obsługującego drukarkę
printer_mock_mode=false     ; true = udawaj drukowanie w samej grze; false = wysyłaj do mostka drukarki
printer_fallback_to_mock=true ; true = jeśli drukarka jest wyłączona, gra się nie zawiesi (użyje symulacji)
```

---

## 6. Jak uruchomić drukarkę paragonową i fizyczne przyciski (`HARDWARE_FESTYN`)

Jeśli chcesz używać prawdziwej drukarki termicznej **80mm (ESC/POS)**, gra komunikuje się z nią przez mały program pomocniczy w folderze `HardwareBridge`.

### Krok 1: Pierwsze przygotowanie (jednorazowo)
Otwórz wiersz polecenia (PowerShell) w folderze `HardwareBridge` i zainstaluj wymagane biblioteki:
```powershell
cd HardwareBridge
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

### Krok 2: Wybór sposobu podłączenia drukarki
Skopiuj plik `.env.example` jako `.env` i ustaw w nim sposób połączenia:
- **`PRINTER_BACKEND=dummy`** — tryb próbny bez fizycznej drukarki (wypisuje gotowy paragon w oknie konsoli).
- **`PRINTER_BACKEND=usb`** — drukarka podpięta kablem USB (wpisz `PRINTER_USB_VENDOR_ID` i `PRINTER_USB_PRODUCT_ID` swojego modelu).
- **`PRINTER_BACKEND=network`** — drukarka sieciowa LAN/Wi-Fi (wpisz jej IP i port `9100`).
- **`PRINTER_BACKEND=serial`** — drukarka na porcie szeregowym (np. `COM3`).

### Krok 3: Uruchomienie mostka przed włączeniem gry
Przed startem gry uruchom w konsoli:
```powershell
uvicorn printer_bridge:app --host 127.0.0.1 --port 5050
```
Zostaw to okno otwarte w tle, a następnie uruchom grę w trybie `HARDWARE_FESTYN`. Każdy paszport i końcowe podsumowanie zmiany zostanie automatycznie sformatowane na szerokość papieru 80mm i wysłane do wydruku.

### Krok 4: Fizyczne przyciski i pieczątki (ESP32 / Arduino)
Jeśli masz zbudowany pulpit z przyciskami arcade i krańcówkami pod pieczątkami, wystarczy że mikrokontroler połączy się z komputerem w tej samej sieci i wyśle po **UDP na port `5055`** jeden z krótkich komunikatów JSON (lub sam tekst):
- `{"action":"NEXT"}` — przycisk przywołania petenta
- `{"action":"INTERROGATE"}` — przycisk przesłuchania
- `{"action":"ACCEPT"}` — krańcówka pieczątki zielonej
- `{"action":"REJECT"}` — krańcówka pieczątki czerwonej
- `{"action":"ALARM"}` — duży grzybek bezpieczeństwa

Alternatywnie możesz podłączyć przyciski przez płytkę USB widzianą przez Windows jako **zwykła klawiatura** (`Spacja`, `E`, `A`, `R`, `F`) albo **gamepad USB** — wtedy nie potrzebujesz nawet konfiguracji sieciowej.

---

## 7. Najczęstsze pytania (FAQ)

- **Czy gra zepsuje się w trybie `HARDWARE_FESTYN`, jeśli nie podłączę drukarki?**  
  Nie. Dzięki ustawieniu `printer_fallback_to_mock=true` w `config.cfg`, gra wykryje brak mostka drukarki i bezpiecznie przejdzie na symulację wydruku bez przerywania rozgrywki.
- **Jak szybko przetestować zestaw 5 stałych przypadków (poprawny, nieważny, poszukiwany, przemytnik, niezgodność)?**  
  W dowolnym momencie naciśnij **`F1`** na klawiaturze (lub ustaw `shift_type="TEST_5"` w `config.cfg`). Klawisz **`F2`** uruchamia tryb szybkiej zmiany (**6 losowych spraw**, idealny na pokaz/festyn).
- **Gdzie znaleźć dokumentację techniczną dla programistów?**  
  Architektura kodu i podział na warstwy (`Core/Data`, `Core/Logic`, `Core/IO`, `UI`, `HardwareBridge`) opisane są w pliku [ARCHITECTURE.md](file:///c:/Users/dawid/Documents/papiery/DOCS/ARCHITECTURE.md).
