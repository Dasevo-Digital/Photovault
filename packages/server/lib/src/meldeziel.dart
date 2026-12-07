/// Die Einstellung für Benachrichtigungen (#535), ohne Abhängigkeiten,
/// damit die Einstellungen sie lesen können.
library;

/// Wie eine Benachrichtigung verschickt wird.
enum Meldeart {
  /// ntfy: Text an die Adresse des Themas, Titel und Priorität als Parameter.
  ntfy,

  /// Gotify: JSON an `…/message?token=…`.
  gotify,

  /// Beliebiger Empfänger: JSON mit `ereignis`, `stufe`, `titel`, `text`.
  webhook,
}

/// Wohin der Server Benachrichtigungen schickt (`PV_MELDEN_URL`, #535).
class Meldeziel {
  Meldeziel(this.adresse, {Meldeart? art, this.token})
    : art = art ?? artVon(adresse);

  final Uri adresse;
  final Meldeart art;

  /// Für ntfy und Webhooks als `Authorization: Bearer`, für Gotify als
  /// `X-Gotify-Key` (`PV_MELDEN_TOKEN`). Bei Gotify kann er auch in der
  /// Adresse stehen.
  final String? token;

  /// Die Art aus der Adresse: `…/message` ist Gotify, ein Host mit „ntfy“
  /// im Namen ntfy, sonst ein Webhook. Ein eigener ntfy-Server unter
  /// anderem Namen braucht `PV_MELDEN_ART=ntfy`.
  static Meldeart artVon(Uri adresse) {
    if (adresse.path.endsWith('/message')) return Meldeart.gotify;
    if (adresse.host.contains('ntfy')) return Meldeart.ntfy;
    return Meldeart.webhook;
  }

  /// Aus `PV_MELDEN_URL`, `PV_MELDEN_ART` und `PV_MELDEN_TOKEN`. `null`
  /// ohne Adresse; wirft [ArgumentError] bei einer falschen Angabe.
  static Meldeziel? aus(Map<String, String> u) {
    final text = (u['PV_MELDEN_URL'] ?? '').trim();
    if (text.isEmpty) return null;
    final adresse = Uri.tryParse(text);
    if (adresse == null ||
        !adresse.hasAuthority ||
        !const {'http', 'https'}.contains(adresse.scheme)) {
      throw ArgumentError('PV_MELDEN_URL: „$text“ ist keine http(s)-Adresse');
    }
    final art = switch ((u['PV_MELDEN_ART'] ?? '').trim().toLowerCase()) {
      '' => null,
      'ntfy' => Meldeart.ntfy,
      'gotify' => Meldeart.gotify,
      'webhook' || 'json' => Meldeart.webhook,
      final w => throw ArgumentError(
        'PV_MELDEN_ART: „$w“ (ntfy, gotify oder webhook)',
      ),
    };
    final token = (u['PV_MELDEN_TOKEN'] ?? '').trim();
    return Meldeziel(adresse, art: art, token: token.isEmpty ? null : token);
  }
}
