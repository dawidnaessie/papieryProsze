# Architektura Projektu — System Kontroli Granicznej (Godot 4.4)

## 1. Struktura Folderów (`res://`)

```text
res://
├── DOCS/
│   └── ARCHITECTURE.md              # Specyfikacja architektury i warstw
├── Core/
│   ├── Data/                        # [FAZA 1] Czyste modele danych (Resource) i generator spraw
│   │   ├── discrepancy.gd
│   │   ├── passport_data.gd
│   │   ├── luggage_scan_data.gd
│   │   ├── traveler_data.gd
│   │   └── case_generator.gd
│   ├── Logic/                       # [FAZA 2] Maszyna stanów zmiany (Autoload: GameManager)
│   │   ├── game_manager.gd
│   │   └── shift_summary.gd
│   └── IO/                          # [FAZA 2] Abstrakcja wejścia i wyjścia dokumentów
│       ├── input_router.gd
│       ├── document_dispatcher.gd
│       ├── document_adapter.gd
│       ├── virtual_desk_adapter.gd
│       ├── thermal_printer_adapter.gd
│       └── hardware_udp_receiver.gd
├── UI/
│   ├── ViewManager/                 # [FAZA 4] Zarządzanie trybami DESKTOP_KBM / HARDWARE_FESTYN
│   │   └── view_manager.gd
│   ├── Booth/                       # [FAZA 3] Okienko odpraw (petent, dialogi, sygnalizacja)
│   ├── Terminal/                    # [FAZA 3] Baza poszukiwanych, skaner RTG, wytyczne
│   ├── Desk/                        # [FAZA 3] Przesuwane dokumenty i pieczątki (tylko DESKTOP_KBM)
│   └── Debug/                       # [FAZA 2] Scena testowa logiki z klawiatury
├── Assets/                          # Grafiki portretów, skanów RTG, czcionki, audio
├── Tests/                           # Sceny i skrypty weryfikujące poszczególne fazy
│   ├── phase1_test.gd
│   └── phase1_test.tscn
├── HardwareBridge/                  # [FAZA 4] Mostek Python (FastAPI + python-escpos)
│   ├── printer_bridge.py
│   └── requirements.txt
└── config.cfg                       # Konfiguracja trybu pracy i monitorów
```

## 2. Reguły Separacji Warstw (Decoupling)

1. **`Core/Data`**: Nie posiada żadnych referencji do `Node`, `Control`, `Input`, `HTTPRequest` ani innych warstw. Zawiera wyłącznie klasy `Resource` oraz bezstanowy/deterministyczny `CaseGenerator`.
2. **`Core/Logic` (`GameManager`)**: Zarządza stanem zmiany (`IDLE -> CALLING_NEXT -> INSPECTING -> DECISION_MADE -> SHIFT_SUMMARY`), czasem oraz punktacją. Komunikuje się z resztą systemu wyłącznie przez sygnały i wywołania na abstrakcjach z `Core/IO`.
3. **`Core/IO`**:
   - `InputRouter` tłumaczy dowolne źródło (kliknięcie UI, klawiatura, USB HID, pakiet UDP z ESP32/Arduino) na czyste sygnały akcji (`req_next_traveler`, `req_accept`, `req_reject`, `req_alarm`, `req_interrogate`).
   - `DocumentDispatcher` deleguje wydanie/wyświetlenie dokumentu do aktywnego adaptera (`VirtualDeskAdapter` lub `ThermalPrinterAdapter`).
4. **`UI/ViewManager`**: Czyta `config.cfg`, aktywuje właściwy `DocumentAdapter` i konfiguruje jedno okno (`DESKTOP_KBM`) albo dwa okna na dwóch monitorach (`HARDWARE_FESTYN`) z ukryciem wirtualnych przycisków i biurka.

## 3. Przepływ Danych w Fazy 1

```text
CaseGenerator.generate_test_suite_5() / generate_shift_cases()
   ├── tworzy PassportData
   ├── tworzy LuggageScanData
   ├── tworzy Array[Discrepancy]
   └── zwraca TravelerData (zwalidowane przez validate_consistency())
```

Każdy obiekt `TravelerData` gwarantuje jednoznaczność rozwiązania (`EXPECTED_ACCEPT`, `EXPECTED_REJECT`, `EXPECTED_DETAIN`), co eliminuje niejednoznaczne stany w trakcie rozgrywki i na festynie.
