# Instrukcja uruchomienia trybu HARDWARE_FESTYN (2 Monitory + Drukarka 80mm + ESP32/Arduino)

## 1. Mostek drukarki (`printer_bridge.py`)
```powershell
cd HardwareBridge
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn printer_bridge:app --host 127.0.0.1 --port 5050
```
Domyślnie `PRINTER_BACKEND=dummy` loguje sformatowany paragon 80mm bez potrzeby podłączania fizycznej drukarki.
Po podłączeniu drukarki USB/LAN ustaw zmienną środowiskową `PRINTER_BACKEND=usb` (lub `network` / `serial`) zgodnie z `.env.example`.

## 2. Konfiguracja Godota (`config.cfg`)
W głównym pliku `config.cfg` ustaw:
- `mode="HARDWARE_FESTYN"`
- `shift_type="FESTYN_6"` (6 petentów / 4 minuty)
- `booth_screen_index=0` (Monitor 1: Okienko odpraw)
- `terminal_screen_index=1` (Monitor 2: Terminal kontrolny)

Możesz także przetestować tryb bez edycji `config.cfg` z linii poleceń:
```powershell
Godot_v4.4.1-stable_win64.exe --path . -- --mode=HARDWARE_FESTYN
```

## 3. Pulpit sprzętowy (UDP -> port 5055)
Mikrokontroler (ESP32 / Arduino) wysyła pakiety UDP na port `5055` jako tekst lub JSON:
- `{"action":"NEXT"}` — przywołanie następnego petenta
- `{"action":"INTERROGATE"}` — przesłuchanie
- `{"action":"ACCEPT"}` — krańcówka pieczątki ACCEPT
- `{"action":"REJECT"}` — krańcówka pieczątki REJECT
- `{"action":"ALARM"}` — grzybek bezpieczeństwa ALARM
