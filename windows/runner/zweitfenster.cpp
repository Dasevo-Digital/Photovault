#include "zweitfenster.h"

#include <flutter/standard_method_codec.h>

#include <optional>
#include <variant>

// Das zweite Fenster der Sichtung (#511, unter Windows #512).
//
// Wie unter macOS bekommt es eine eigene kleine Engine, hier mit dem
// Einstieg zweitfensterEinstieg aus lib/main.dart. Sie oeffnet keine
// Datenbank; sie zeigt nur, was das Hauptprogramm ihr ueber diesen Teil
// schickt, und schickt Tasten zurueck. Plugins bekommt sie keine, sie
// braucht keine.

namespace {

std::wstring Utf16AusUtf8(const std::string& text) {
  if (text.empty()) return std::wstring();
  int laenge = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(),
                                   static_cast<int>(text.size()), nullptr, 0);
  if (laenge <= 0) return std::wstring();
  std::wstring ergebnis(laenge, L'\0');
  MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(),
                      static_cast<int>(text.size()), ergebnis.data(), laenge);
  return ergebnis;
}

struct Bildschirme {
  HMONITOR hier;
  HMONITOR anderer;
};

BOOL CALLBACK BildschirmGefunden(HMONITOR bildschirm, HDC, LPRECT,
                                 LPARAM daten) {
  auto* b = reinterpret_cast<Bildschirme*>(daten);
  if (bildschirm != b->hier && b->anderer == nullptr) b->anderer = bildschirm;
  return TRUE;
}

std::unique_ptr<flutter::EncodableValue> Kopie(
    const flutter::EncodableValue* wert) {
  return wert != nullptr ? std::make_unique<flutter::EncodableValue>(*wert)
                         : nullptr;
}

}  // namespace

// ---------------------------------------------------------------------------
// Das Fenster
// ---------------------------------------------------------------------------

ZweitesFlutterFenster::ZweitesFlutterFenster(
    const flutter::DartProject& projekt)
    : projekt_(projekt) {
  // Die gemerkte Lage gehoert dem Hauptfenster.
  SetzeLageMerken(false);
}

ZweitesFlutterFenster::~ZweitesFlutterFenster() {
  // Hier und nicht erst in ~Win32Window: Dort waeren steuerung_ und der
  // Rueckruf schon weg, und OnDestroy liefe nur noch in der Grundfassung.
  Destroy();
}

void ZweitesFlutterFenster::SetzeBeimSchliessen(
    std::function<void()> rueckruf) {
  beim_schliessen_ = std::move(rueckruf);
}

void ZweitesFlutterFenster::Platziere(const RECT& ziel, bool halten) {
  ziel_ = ziel;
  ziel_halten_ = true;
  ziel_immer_ = halten;
  SetWindowPos(GetHandle(), nullptr, ziel.left, ziel.top,
               ziel.right - ziel.left, ziel.bottom - ziel.top,
               SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
}

bool ZweitesFlutterFenster::OnCreate() {
  if (!Win32Window::OnCreate()) return false;
  RECT rahmen = GetClientArea();
  steuerung_ = std::make_unique<flutter::FlutterViewController>(
      rahmen.right - rahmen.left, rahmen.bottom - rahmen.top, projekt_);
  if (!steuerung_->engine() || !steuerung_->view()) return false;
  SetChildContent(steuerung_->view()->GetNativeWindow());
  // Sichtbar erst mit dem ersten Bild, wie das Hauptfenster.
  steuerung_->engine()->SetNextFrameCallback([this]() {
    Show();
    SetForegroundWindow(GetHandle());
    ziel_halten_ = ziel_immer_;
  });
  steuerung_->ForceRedraw();
  return true;
}

void ZweitesFlutterFenster::OnDestroy() {
  if (beim_schliessen_) {
    auto rueckruf = std::move(beim_schliessen_);
    beim_schliessen_ = nullptr;
    rueckruf();
  }
  steuerung_ = nullptr;
  Win32Window::OnDestroy();
}

LRESULT ZweitesFlutterFenster::MessageHandler(HWND fenster,
                                              UINT const nachricht,
                                              WPARAM const wparam,
                                              LPARAM const lparam) noexcept {
  // Vor Flutter: Die Engine faengt WM_CLOSE ab, wenn sie meint, es sei
  // das letzte Fenster, und fragt dann, ob das *Programm* enden darf. Die
  // zweite Engine haette ja gesagt.
  if (nachricht == WM_CLOSE) {
    DestroyWindow(fenster);
    return 0;
  }
  if (steuerung_) {
    std::optional<LRESULT> ergebnis = steuerung_->HandleTopLevelWindowProc(
        fenster, nachricht, wparam, lparam);
    if (ergebnis) return *ergebnis;
  }
  if (nachricht == WM_DPICHANGED && ziel_halten_) {
    SetWindowPos(fenster, nullptr, ziel_.left, ziel_.top,
                 ziel_.right - ziel_.left, ziel_.bottom - ziel_.top,
                 SWP_NOZORDER | SWP_NOACTIVATE);
    return 0;
  }
  return Win32Window::MessageHandler(fenster, nachricht, wparam, lparam);
}

// ---------------------------------------------------------------------------
// Der Kanal
// ---------------------------------------------------------------------------

Zweitfenster::Zweitfenster(flutter::BinaryMessenger* messenger,
                           HWND hauptfenster)
    : hauptfenster_(hauptfenster) {
  kanal_ = std::make_unique<Kanal>(
      messenger, "photo_vault/zweitfenster",
      &flutter::StandardMethodCodec::GetInstance());
  kanal_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& aufruf,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 ergebnis) { Behandle(aufruf, std::move(ergebnis)); });
}

Zweitfenster::~Zweitfenster() {
  haupt_weg_ = true;
  kanal_->SetMethodCallHandler(nullptr);
  Schliesse();
  fenster_.reset();
}

void Zweitfenster::Schliesse() {
  if (fenster_ && fenster_->GetHandle() != nullptr) {
    // Ruft ueber OnDestroy Geschlossen() und baut dann die Engine ab.
    DestroyWindow(fenster_->GetHandle());
  }
}

void Zweitfenster::Behandle(
    const flutter::MethodCall<flutter::EncodableValue>& aufruf,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
        ergebnis) {
  const std::string& methode = aufruf.method_name();
  const auto* karte = std::get_if<flutter::EncodableMap>(aufruf.arguments());
  if (methode == "oeffne") {
    std::string titel = "Photo Vault";
    bool vollbild = true;
    if (karte != nullptr) {
      auto t = karte->find(flutter::EncodableValue("titel"));
      if (t != karte->end()) {
        if (const auto* s = std::get_if<std::string>(&t->second)) titel = *s;
      }
      auto v = karte->find(flutter::EncodableValue("vollbild"));
      if (v != karte->end()) {
        if (const auto* b = std::get_if<bool>(&v->second)) vollbild = *b;
      }
    }
    ergebnis->Success(flutter::EncodableValue(Oeffne(titel, vollbild)));
  } else if (methode == "zeige") {
    wartend_ = Kopie(aufruf.arguments());
    if (bereit_ && inhalt_ && wartend_) {
      inhalt_->InvokeMethod("zeige", Kopie(wartend_.get()));
    }
    ergebnis->Success();
  } else if (methode == "schliesse") {
    // Gleich und nicht ueber WM_CLOSE: Ein sofort folgendes "oeffne"
    // faende sonst noch das alte Fenster vor.
    Schliesse();
    ergebnis->Success();
  } else {
    ergebnis->NotImplemented();
  }
}

void Zweitfenster::BehandleInhalt(
    const flutter::MethodCall<flutter::EncodableValue>& aufruf,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
        ergebnis) {
  const std::string& methode = aufruf.method_name();
  if (methode == "bereit") {
    bereit_ = true;
    if (wartend_ && inhalt_) {
      inhalt_->InvokeMethod("zeige", Kopie(wartend_.get()));
    }
    if (!haupt_weg_) kanal_->InvokeMethod("bereit", nullptr);
  } else if (methode == "taste") {
    if (!haupt_weg_) kanal_->InvokeMethod("taste", Kopie(aufruf.arguments()));
  } else if (methode == "schliessen") {
    // Nicht hier abbauen: Der Aufruf kommt aus genau der Engine, die das
    // Schliessen beendet.
    if (fenster_ && fenster_->GetHandle() != nullptr) {
      PostMessage(fenster_->GetHandle(), WM_CLOSE, 0, 0);
    }
  } else {
    ergebnis->NotImplemented();
    return;
  }
  ergebnis->Success();
}

bool Zweitfenster::Oeffne(const std::string& titel, bool vollbild) {
  if (offen_ && fenster_ && fenster_->GetHandle() != nullptr) {
    ShowWindow(fenster_->GetHandle(), SW_RESTORE);
    SetForegroundWindow(fenster_->GetHandle());
    return true;
  }
  // Ein frueheres, laengst geschlossenes Fenster.
  fenster_.reset();
  bereit_ = false;

  flutter::DartProject projekt(L"data");
  projekt.set_dart_entrypoint("zweitfensterEinstieg");
  auto fenster = std::make_unique<ZweitesFlutterFenster>(projekt);
  if (!fenster->Create(Utf16AusUtf8(titel), Win32Window::Point(10, 10),
                       Win32Window::Size(1280, 720))) {
    return false;
  }
  // Ab hier kann jederzeit etwas aus der zweiten Engine kommen: Schon beim
  // Platzieren wartet Flutter auf ein Bild in der neuen Groesse und
  // arbeitet dabei ihre Nachrichten ab, ihr "bereit" eingeschlossen. Alles,
  // was BehandleInhalt braucht, steht deshalb vorher fest. (Kaeme "bereit"
  // noch vor dem Kanal, wiederholt die zweite Engine es.)
  inhalt_ = std::make_unique<Kanal>(
      fenster->steuerung()->engine()->messenger(),
      "photo_vault/zweitfenster/inhalt",
      &flutter::StandardMethodCodec::GetInstance());
  inhalt_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& aufruf,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 ergebnis) { BehandleInhalt(aufruf, std::move(ergebnis)); });
  fenster->SetzeBeimSchliessen([this]() { Geschlossen(); });
  fenster_ = std::move(fenster);
  offen_ = true;
  Platziere(fenster_.get(), vollbild);
  return true;
}

void Zweitfenster::Platziere(ZweitesFlutterFenster* fenster, bool vollbild) {
  // Ein anderer Bildschirm als der des Hauptfensters, wenn es einen gibt.
  Bildschirme b = {MonitorFromWindow(hauptfenster_, MONITOR_DEFAULTTONEAREST),
                   nullptr};
  EnumDisplayMonitors(nullptr, nullptr, BildschirmGefunden,
                      reinterpret_cast<LPARAM>(&b));
  MONITORINFO info = {};
  info.cbSize = sizeof(MONITORINFO);
  if (b.anderer != nullptr && GetMonitorInfo(b.anderer, &info)) {
    if (vollbild) {
      // Randlos ueber den ganzen Bildschirm; Esc oder Alt+F4 schliessen.
      SetWindowLongPtr(fenster->GetHandle(), GWL_STYLE,
                       WS_POPUP | WS_CLIPCHILDREN);
      fenster->Platziere(info.rcMonitor, true);
    } else {
      fenster->Platziere(info.rcWork, false);
    }
    return;
  }
  if (GetMonitorInfo(b.hier, &info)) {
    // Nur ein Bildschirm: ein Fenster, halb so gross, in der Mitte.
    const RECT& v = info.rcWork;
    const LONG breite = (v.right - v.left) / 2;
    const LONG hoehe = (v.bottom - v.top) / 2;
    RECT ziel = {v.left + breite / 2, v.top + hoehe / 2,
                 v.left + breite / 2 + breite, v.top + hoehe / 2 + hoehe};
    fenster->Platziere(ziel, false);
  }
}

void Zweitfenster::Geschlossen() {
  // Vor der Engine, die gleich danach abgebaut wird.
  if (inhalt_) {
    inhalt_->SetMethodCallHandler(nullptr);
    inhalt_.reset();
  }
  wartend_.reset();
  bereit_ = false;
  if (!offen_) return;
  offen_ = false;
  if (!haupt_weg_) kanal_->InvokeMethod("geschlossen", nullptr);
}
