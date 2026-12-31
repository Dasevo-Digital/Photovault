package de.dasevo.photovault

import android.content.ClipData
import android.content.ClipDescription
import android.content.Intent
import android.net.Uri
import android.os.SystemClock
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Fotos aus dem Archiv für andere Apps (#761, lib/abgabe/): Fragt ein
 * Messenger, eine Mail-App oder ein Formular im Browser nach einem Foto
 * (`GET_CONTENT`, `PICK`), steht Photo Vault neben der Galerie zur Wahl.
 *
 * **Eine eigene Activity mit eigenem Einstieg in Dart** (`abgabe` in
 * lib/main.dart), nicht MainActivity: Die liefe mit ihrer ganzen Sitzung
 * an – Abgleich, Sicherung, Kopie der Bibliothek –, und läuft die App
 * schon, legte Android für den Aufruf eine zweite davon an. Die Auswahl
 * spricht nur mit dem Server und liest von der Kopie nur die Privatzonen.
 *
 * FragmentActivity wie MainActivity: Die App-Sperre (local_auth, #376)
 * gilt auch hier und braucht sie für den Dialog zum Fingerabdruck.
 *
 * Zurück gehen die Dateien als `content://` über [Abgabedatei] mit
 * Leserecht für die aufrufende App – mehrere über ClipData, wenn sie
 * `EXTRA_ALLOW_MULTIPLE` gesetzt hat.
 */
class Abgabe : FlutterFragmentActivity() {
    override fun getDartEntrypointFunctionName() = "abgabe"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val bote = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(bote, "de.dasevo.photovault/abgabe").setMethodCallHandler { aufruf, antwort ->
            when (aufruf.method) {
                "anfrage" -> antwort.success(anfrage())
                "fertig" -> {
                    val dateien = aufruf.argument<List<Map<String, Any?>>>("dateien").orEmpty()
                    val fehler = gibZurueck(dateien)
                    if (fehler == null) antwort.success(null) else antwort.error(fehler, null, null)
                }
                "abbrechen" -> {
                    setResult(RESULT_CANCELED)
                    antwort.success(null)
                    finish()
                }
                else -> antwort.notImplemented()
            }
        }
        // Die App-Sperre (lib/app_sperre.dart) wie in MainActivity: kein Bild
        // im Umschalter und keine Bildschirmfotos, solange sie an ist, und die
        // Laufzeit des Geräts für ihre Frist. Was sonst über diesen Kanal geht
        // (Widget, Sprache), gehört der App.
        MethodChannel(bote, "de.dasevo.photovault/gemeinsam").setMethodCallHandler { aufruf, antwort ->
            when (aufruf.method) {
                "abdeckung" -> {
                    if (aufruf.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    antwort.success(null)
                }
                "laufzeit" -> antwort.success(SystemClock.elapsedRealtime())
                else -> antwort.notImplemented()
            }
        }
    }

    /**
     * Was die aufrufende App will: die Arten (`EXTRA_MIME_TYPES`, sonst die
     * des Intents – bei `PICK` mit einer Adresse der Mediathek etwa
     * `vnd.android.cursor.dir/image`), ob mehrere gehen, und ihr Name für
     * die Überschrift. Dart entscheidet daraus, was es anbietet.
     */
    private fun anfrage(): Map<String, Any?> {
        val absicht = intent
        val arten = absicht?.getStringArrayExtra(Intent.EXTRA_MIME_TYPES)
            ?.filterNotNull()
            ?.takeIf { it.isNotEmpty() }
            ?: listOfNotNull(absicht?.resolveType(contentResolver))
        return mapOf(
            "arten" to arten,
            "mehrere" to (absicht?.getBooleanExtra(Intent.EXTRA_ALLOW_MULTIPLE, false) == true),
            "aufrufer" to aufrufer(),
        )
    }

    /** Der Name der App, die gefragt hat – sie sieht Android ohnehin. */
    private fun aufrufer(): String? = try {
        callingActivity?.packageName?.let {
            packageManager.getApplicationLabel(packageManager.getApplicationInfo(it, 0)).toString()
        }
    } catch (_: Exception) {
        null
    }

    /**
     * Gibt [dateien] (`pfad`, `art`) als Ergebnis zurück und schliesst; sonst
     * der Grund. Nur Dateien unter `cache/abgabe/` (res/xml/abgabe_pfade.xml):
     * Für alles andere verweigert der FileProvider eine Adresse.
     */
    private fun gibZurueck(dateien: List<Map<String, Any?>>): String? {
        val adressen = ArrayList<Pair<Uri, String>>()
        try {
            for (d in dateien) {
                val pfad = d["pfad"] as? String ?: continue
                val uri = FileProvider.getUriForFile(this, "$packageName.abgabe", File(pfad))
                val art = d["art"] as? String
                    ?: contentResolver.getType(uri)
                    ?: "application/octet-stream"
                adressen.add(uri to art)
            }
        } catch (_: IllegalArgumentException) {
            return "pfad"
        }
        if (adressen.isEmpty()) return "leer"
        val (erste, ersteArt) = adressen.first()
        val clip = ClipData(
            ClipDescription("Photo Vault", adressen.map { it.second }.distinct().toTypedArray()),
            ClipData.Item(erste),
        )
        for ((uri, _) in adressen.drop(1)) clip.addItem(ClipData.Item(uri))
        val ergebnis = Intent()
            .setDataAndType(erste, ersteArt)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        ergebnis.clipData = clip
        setResult(RESULT_OK, ergebnis)
        finish()
        return null
    }
}

/** Die Dateien, die die Auswahl an andere Apps gibt (#761). */
class Abgabedatei : FileProvider()
