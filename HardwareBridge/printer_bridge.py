"""Lokalny mostek drukarki termicznej 80mm (ESC/POS) dla trybu HARDWARE_FESTYN.

Odbiera asynchroniczne żądania HTTP POST (/print) z Godota (ThermalPrinterAdapter),
waliduje schematy JSON przez Pydantic i formatuje realistyczne paszporty
oraz paragony końcowe zmiany na drukarkę paragonową 80mm.
"""

from __future__ import annotations

import logging
import os
from typing import Annotated, Literal, Union

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
import uvicorn

try:
    from escpos.printer import Dummy as EscposDummy
    from escpos.printer import Network as EscposNetwork
    from escpos.printer import Serial as EscposSerial
    from escpos.printer import Usb as EscposUsb
    ESCPOS_AVAILABLE = True
except ImportError:  # pragma: no cover - fallback gdy python-escpos nie jest zainstalowany
    EscposDummy = None
    EscposNetwork = None
    EscposSerial = None
    EscposUsb = None
    ESCPOS_AVAILABLE = False


logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO").upper(),
    format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
)
logger = logging.getLogger("printer_bridge")


LINE_WIDTH_80MM = 42
PL_TRANSLITERATION_MAP = str.maketrans(
    {
        "ą": "a",
        "ć": "c",
        "ę": "e",
        "ł": "l",
        "ń": "n",
        "ó": "o",
        "ś": "s",
        "ź": "z",
        "ż": "z",
        "Ą": "A",
        "Ć": "C",
        "Ę": "E",
        "Ł": "L",
        "Ń": "N",
        "Ó": "O",
        "Ś": "S",
        "Ź": "Z",
        "Ż": "Z",
    }
)


class PassportPayload(BaseModel):
    """Dane paszportu serializowane przez Godot PassportData.to_dict()."""

    document_number: str
    country_code: str
    issuing_authority: str = ""
    full_name: str
    date_of_birth: str
    sex: str = "M"
    issue_date: str = ""
    expiry_date: str
    portrait_id: str = ""
    visa_type: str = ""
    declared_purpose: str = ""
    security_stamp_code: str = ""
    mrz_line_1: str = ""
    mrz_line_2: str = ""


class PassportPrintRequest(BaseModel):
    """Żądanie wydruku paszportu podróżnego na papierze 80mm."""

    doc_type: Literal["PASSPORT"]
    case_id: str
    spoken_purpose: str = ""
    baggage_tag_id: str = ""
    passport: PassportPayload


class DecisionLogEntry(BaseModel):
    """Pojedynczy wpis w raporcie decyzji z zakończonej zmiany."""

    case_id: str
    traveler_name: str
    expected: str
    player_decision: str
    is_correct: bool
    reason: str = ""


class ShiftSummaryPayload(BaseModel):
    """Dane podsumowania zmiany serializowane przez ShiftSummary.to_dict()."""

    shift_id: str
    total_travelers: int
    processed_count: int
    correct_decisions: int
    wrong_decisions: int
    score: int
    elapsed_seconds: float
    time_limit_seconds: float
    ended_by_timeout: bool = False
    grade: str
    rank_title: str = ""
    bribers_caught: int = 0
    smugglers_caught: int = 0
    bribes_taken: int = 0
    dirty_cash_pln: int = 0
    corruption_risk: int = 0
    audit_triggered: bool = False
    audit_result: str = "BRAK_ZARZUTOW"
    decision_log: list[DecisionLogEntry] = Field(default_factory=list)


class ShiftSummaryPrintRequest(BaseModel):
    """Żądanie wydruku paragonu podsumowania zmiany."""

    doc_type: Literal["SHIFT_SUMMARY"]
    summary: ShiftSummaryPayload


PrintRequest = Annotated[
    Union[PassportPrintRequest, ShiftSummaryPrintRequest],
    Field(discriminator="doc_type"),
]


class PrintResponse(BaseModel):
    """Odpowiedź HTTP zwracana do Godota po przetworzeniu wydruku."""

    status: str
    doc_type: str
    backend: str
    bytes_sent: int
    preview_text: str


class PrinterSettings(BaseModel):
    """Konfiguracja połączenia z fizyczną drukarką ESC/POS 80mm."""

    backend: Literal["dummy", "usb", "network", "serial"] = "dummy"
    usb_vendor_id: int = 0x04B8
    usb_product_id: int = 0x0202
    network_host: str = "192.168.1.100"
    network_port: int = 9100
    serial_port: str = "COM3"
    serial_baudrate: int = 9600
    ascii_transliterate: bool = True

    @classmethod
    def from_env(cls) -> PrinterSettings:
        """Wczytuje ustawienia drukarki ze zmiennych środowiskowych."""
        backend_raw = os.getenv("PRINTER_BACKEND", "dummy").strip().lower()
        if backend_raw not in {"dummy", "usb", "network", "serial"}:
            logger.warning("Nieznany PRINTER_BACKEND=%s, przełączam na dummy.", backend_raw)
            backend_raw = "dummy"

        return cls(
            backend=backend_raw,  # type: ignore[arg-type]
            usb_vendor_id=int(os.getenv("PRINTER_USB_VENDOR_ID", "0x04b8"), 16),
            usb_product_id=int(os.getenv("PRINTER_USB_PRODUCT_ID", "0x0202"), 16),
            network_host=os.getenv("PRINTER_NETWORK_HOST", "192.168.1.100"),
            network_port=int(os.getenv("PRINTER_NETWORK_PORT", "9100")),
            serial_port=os.getenv("PRINTER_SERIAL_PORT", "COM3"),
            serial_baudrate=int(os.getenv("PRINTER_SERIAL_BAUDRATE", "9600")),
            ascii_transliterate=os.getenv("PRINTER_ASCII_TRANSLITERATE", "true").lower() == "true",
        )


def normalize_text(text: str, transliterate: bool) -> str:
    """Opcjonalnie konwertuje polskie znaki do bezpiecznego ASCII dla drukarek ESC/POS."""
    return text.translate(PL_TRANSLITERATION_MAP) if transliterate else text


def format_passport_lines(req: PassportPrintRequest, transliterate: bool) -> list[str]:
    """Formatuje paszport podróżnego do szerokości rolki termicznej 80mm (42 znaki)."""
    p = req.passport
    sep = "=" * LINE_WIDTH_80MM
    thin = "-" * LINE_WIDTH_80MM
    lines = [
        sep,
        "   DOKUMENT PODROZNEGO / PASZPORT (80MM)  ",
        f"   KRAJ WYDANIA: {p.country_code:<6}  SPRAWA: {req.case_id}",
        sep,
        f"NR DOKUMENTU : {p.document_number}",
        f"IMIE/NAZWISKO: {p.full_name}",
        f"DATA URODZ.  : {p.date_of_birth}   PLEC: {p.sex}",
        f"WYDANY DNIA  : {p.issue_date}",
        f"WAZNY DO     : {p.expiry_date}",
        thin,
        f"WIZA         : {p.visa_type}",
        f"CEL W WIZIE  : {p.declared_purpose}",
        f"CEL USTNY    : {req.spoken_purpose}",
        f"KWIT BAGAZU  : {req.baggage_tag_id}",
        f"PIECZEC ZAB. : {p.security_stamp_code}",
        f"ID PORTRETU  : {p.portrait_id}",
        thin,
        "STREFA MASZYNOWA (MRZ):",
        p.mrz_line_1[:LINE_WIDTH_80MM],
        p.mrz_line_2[:LINE_WIDTH_80MM],
        sep,
        "   OKAZ DOKUMENT FUNKCJONARIUSZOWI SG     ",
        sep,
    ]
    return [normalize_text(line, transliterate) for line in lines]


def format_shift_summary_lines(req: ShiftSummaryPrintRequest, transliterate: bool) -> list[str]:
    """Formatuje paragon końcowy zmiany celnika na rolkę 80mm."""
    s = req.summary
    sep = "=" * LINE_WIDTH_80MM
    thin = "-" * LINE_WIDTH_80MM
    lines = [
        sep,
        "   STRAZ GRANICZNA - PRZEJSCIE WSCHODNIE  ",
        "        RAPORT KONCOWY ZMIANY (80MM)      ",
        sep,
        f"ID ZMIANY    : {s.shift_id}",
        f"RANGA        : {s.rank_title or 'FUNKCJONARIUSZ'}",
        f"OCENA SLUZB. : {s.grade}",
        f"WYNIK PUNKTY : {s.score} pkt",
        f"ODPRAWIONO   : {s.processed_count} / {s.total_travelers}",
        f"POPRAWNE     : {s.correct_decisions}   BLEDNE: {s.wrong_decisions}",
        f"PRZEMYTNICY  : {s.smugglers_caught}   LAPOWKARZE: {s.bribers_caught}",
        f"BRUDNA KASA  : {s.dirty_cash_pln} zl ({s.bribes_taken}x)",
        f"AUDYT WEW.   : {s.audit_result}",
        f"CZAS ZMIANY  : {s.elapsed_seconds:.1f}s / {s.time_limit_seconds:.0f}s",
        f"LIMIT CZASU  : {'TAK' if s.ended_by_timeout else 'NIE'}",
        thin,
        "LOG ODPRAW:",
    ]
    for entry in s.decision_log:
        status_tag = "OK " if entry.is_correct else "ERR"
        lines.append(
            f"[{status_tag}] {entry.case_id} {entry.traveler_name[:16]:<16} "
            f"{entry.player_decision}/{entry.expected}"
        )
    lines.extend(
        [
            sep,
            "   DZIEKUJEMY ZA SLUZBE NA STANOWISKU!   ",
            sep,
        ]
    )
    return [normalize_text(line, transliterate) for line in lines]


class EscPosPrinterService:
    """Warstwa wykonawcza drukowania ESC/POS z obsługą trybu Dummy oraz sprzętu."""

    def __init__(self, settings: PrinterSettings) -> None:
        self.settings = settings

    def print_lines(self, lines: list[str], title_banner: str) -> tuple[int, str]:
        """Wysyła sformatowane linie na drukarkę ESC/POS lub bufor Dummy."""
        preview_text = "\n".join(lines)
        if not ESCPOS_AVAILABLE or self.settings.backend == "dummy":
            if ESCPOS_AVAILABLE and EscposDummy is not None:
                printer = EscposDummy()
                self._emit_to_escpos(printer, lines, title_banner)
                raw_bytes = printer.output
                return len(raw_bytes), preview_text
            return len(preview_text.encode("utf-8")), preview_text

        printer = self._open_hardware_printer()
        try:
            self._emit_to_escpos(printer, lines, title_banner)
            return len(preview_text.encode("utf-8")), preview_text
        finally:
            try:
                printer.close()
            except Exception as close_exc:  # pragma: no cover
                logger.warning("Nie udało się zamknąć portu drukarki: %s", close_exc)

    def _open_hardware_printer(self) -> object:
        """Tworzy połączenie z fizyczną drukarką zgodnie z konfiguracją."""
        if self.settings.backend == "usb":
            return EscposUsb(self.settings.usb_vendor_id, self.settings.usb_product_id)
        if self.settings.backend == "network":
            return EscposNetwork(self.settings.network_host, port=self.settings.network_port)
        if self.settings.backend == "serial":
            return EscposSerial(
                devfile=self.settings.serial_port,
                baudrate=self.settings.serial_baudrate,
            )
        raise ValueError(f"Nieobsługiwany backend drukarki: {self.settings.backend}")

    def _emit_to_escpos(self, printer: object, lines: list[str], title_banner: str) -> None:
        """Formatuje nagłówek ESC/POS, treść oraz cięcie papieru."""
        printer.set(align="center", bold=True, width=1, height=1)  # type: ignore[attr-defined]
        printer.text(f"{title_banner}\n")  # type: ignore[attr-defined]
        printer.set(align="left", bold=False, width=1, height=1)  # type: ignore[attr-defined]
        for line in lines:
            printer.text(f"{line}\n")  # type: ignore[attr-defined]
        printer.text("\n")  # type: ignore[attr-defined]
        printer.cut()  # type: ignore[attr-defined]


settings = PrinterSettings.from_env()
printer_service = EscPosPrinterService(settings)
app = FastAPI(
    title="Border Checkpoint ESC/POS Bridge",
    version="1.0.0",
    description="Mostek HTTP -> ESC/POS (80mm) dla gry kontroli granicznej.",
)


@app.get("/health")
def health_check() -> dict[str, object]:
    """Zwraca stan gotowości mostka i skonfigurowany backend drukarki."""
    return {
        "status": "ok",
        "backend": settings.backend,
        "escpos_installed": ESCPOS_AVAILABLE,
    }


@app.post("/print", response_model=PrintResponse)
def print_document(request: PrintRequest) -> PrintResponse:
    """Odbiera dokument z Godota (PASSPORT lub SHIFT_SUMMARY) i drukuje go na rolce 80mm."""
    try:
        if isinstance(request, PassportPrintRequest):
            lines = format_passport_lines(request, settings.ascii_transliterate)
            banner = "STRAZ GRANICZNA RP"
        else:
            lines = format_shift_summary_lines(request, settings.ascii_transliterate)
            banner = "PODSUMOWANIE ZMIANY"

        bytes_sent, preview_text = printer_service.print_lines(lines, banner)
        logger.info(
            "Wydrukowano %s (%d bajtów, backend=%s):\n%s",
            request.doc_type,
            bytes_sent,
            settings.backend,
            preview_text,
        )
        return PrintResponse(
            status="printed",
            doc_type=request.doc_type,
            backend=settings.backend,
            bytes_sent=bytes_sent,
            preview_text=preview_text,
        )
    except Exception as exc:
        logger.exception("Błąd drukowania dokumentu %s", request.doc_type)
        raise HTTPException(status_code=500, detail=f"Błąd drukarki ESC/POS: {exc}") from exc


if __name__ == "__main__":
    host = os.getenv("BRIDGE_HOST", "127.0.0.1")
    port = int(os.getenv("BRIDGE_PORT", "5050"))
    uvicorn.run(app, host=host, port=port)
