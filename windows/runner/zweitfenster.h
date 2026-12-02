#ifndef RUNNER_ZWEITFENSTER_H_
#define RUNNER_ZWEITFENSTER_H_

#include <flutter/binary_messenger.h>
#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <functional>
#include <memory>
#include <string>

#include "win32_window.h"

// Das zweite Fenster der Sichtung (#511, unter Windows #512): eine eigene
// kleine Engine mit dem Einstieg zweitfensterEinstieg (lib/main.dart).
// Siehe zweitfenster.cpp und lib/services/zweitfenster.dart.
class ZweitesFlutterFenster : public Win32Window {
 public:
  explicit ZweitesFlutterFenster(const flutter::DartProject& projekt);
  ~ZweitesFlutterFenster() override;

  flutter::FlutterViewController* steuerung() { return steuerung_.get(); }

  // Wird gerufen, bevor die Engine abgebaut wird.
  void SetzeBeimSchliessen(std::function<void()> rueckruf);

  // Legt Ort und Groesse fest. [halten]: auch dann, wenn Windows beim
  // Wechsel auf einen Bildschirm mit anderer Aufloesung (DPI) eine andere
  // Groesse vorschlaegt – fuer das Vollbild, das immer den ganzen
  // Bildschirm fuellt.
  void Platziere(const RECT& ziel, bool halten);

 protected:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND fenster, UINT const nachricht,
                         WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  flutter::DartProject projekt_;
  std::unique_ptr<flutter::FlutterViewController> steuerung_;
  std::function<void()> beim_schliessen_;
  RECT ziel_ = {};
  // Bis zum ersten Bild gilt [ziel_] immer; das Vollbild auch danach.
  bool ziel_halten_ = false;
  bool ziel_immer_ = false;
};

// Der Kanal photo_vault/zweitfenster des Hauptprogramms und das Fenster
// dazu.
class Zweitfenster {
 public:
  Zweitfenster(flutter::BinaryMessenger* messenger, HWND hauptfenster);
  ~Zweitfenster();

  // Ob das zweite Fenster gerade offen ist.
  bool offen() const { return offen_; }

  // Schliesst es sofort, ohne Umweg ueber die Nachrichtenschleife.
  void Schliesse();

 private:
  using Kanal = flutter::MethodChannel<flutter::EncodableValue>;

  void Behandle(const flutter::MethodCall<flutter::EncodableValue>& aufruf,
                std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                    ergebnis);
  void BehandleInhalt(
      const flutter::MethodCall<flutter::EncodableValue>& aufruf,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
          ergebnis);
  bool Oeffne(const std::string& titel, bool vollbild);
  void Platziere(ZweitesFlutterFenster* fenster, bool vollbild);
  void Geschlossen();

  // Zum Hauptprogramm.
  std::unique_ptr<Kanal> kanal_;
  HWND hauptfenster_;
  // Das Hauptprogramm wird abgebaut: Dann geht nichts mehr an seine Engine.
  bool haupt_weg_ = false;

  // Bleibt nach dem Schliessen stehen, bis das naechste Fenster kommt: Nach
  // WM_DESTROY schickt Windows noch WM_NCDESTROY an das Objekt.
  std::unique_ptr<ZweitesFlutterFenster> fenster_;
  bool offen_ = false;
  // Zur zweiten Engine.
  std::unique_ptr<Kanal> inhalt_;
  // Ob die zweite Engine schon zuhoert; bis dahin wartet der letzte Inhalt.
  bool bereit_ = false;
  std::unique_ptr<flutter::EncodableValue> wartend_;
};

#endif  // RUNNER_ZWEITFENSTER_H_
