package de.dasevo.photovault

import android.app.Activity
import android.app.AlertDialog
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import de.dasevo.photovault.Fotowidget.Companion.objekte
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlin.concurrent.thread

/**
 * Die Wahl der Quelle beim Hinzufügen des Widgets „Fotos aus …“ (#701) –
 * und später über „Widget anpassen“: „Vor x Jahren“, ein Album, ein
 * geteiltes Album oder eine Person, vom Server gelesen.
 *
 * Ist die App-Sperre an, gibt es nur „Vor x Jahren“: Die Liste stünde
 * sonst ohne Entsperren der App da, mit den Namen von Alben und Personen.
 *
 * Bei einem eigenen Album oder einer Person fragt sie vorher den Server
 * nach heiklen Fotos (#727) – das Widget zeigt sie auf dem
 * Startbildschirm. „Trotzdem zeigen“ merkt der Server sich je Foto,
 * „Weglassen“ das Widget. Geteilte Alben gehören anderen Konten, und
 * „Vor x Jahren“ wechselt täglich: Dort wird nicht gefragt.
 */
class FotowidgetWahl : Activity() {
    private var id = AppWidgetManager.INVALID_APPWIDGET_ID

    // In der Sprache der App (#733) wie das Widget selbst.
    override fun attachBaseContext(neu: Context) {
        super.attachBaseContext(Sprachwahl.kontext(neu))
    }

    private class Quelle(val kennung: String, val name: String, val anzeige: String)

    private class Heikel(val id: String, val zeile: String)

    /** Die Liste der Quellen, für den Schritt zurück. */
    private var quellen: List<Quelle> = emptyList()
    private var hinweis: String? = null

    /** Ein Schritt läuft noch – das Schliessen eines Dialogs beendet dann nicht. */
    private var weiter = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        id = intent?.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        setResult(RESULT_CANCELED, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        // Nur für ein eigenes Widget – die Activity ist für den Launcher offen.
        val info = AppWidgetManager.getInstance(this).getAppWidgetInfo(id)
        if (id == AppWidgetManager.INVALID_APPWIDGET_ID || info?.provider?.className != Fotowidget::class.java.name) {
            finish()
            return
        }
        thread {
            val (quellen, hinweis) = lies()
            runOnUiThread {
                this.quellen = quellen
                this.hinweis = hinweis
                if (!isFinishing) zeige()
            }
        }
    }

    private fun lies(): Pair<List<Quelle>, String?> {
        val jahre = getString(R.string.fotowidget_jahre)
        val liste = mutableListOf(Quelle("jahre", jahre, jahre))
        val stand = Fotowidgetstand(applicationContext)
        val v = stand.verbindung() ?: return liste to getString(R.string.fotowidget_anmelden)
        if (stand.appSperre) return liste to getString(R.string.fotowidget_wahl_gesperrt)
        try {
            v.json("api/v1/alben").optJSONArray("alben").objekte()
                .filter { it.optInt("anzahl") > 0 }
                .forEach {
                    val name = it.optString("name")
                    liste.add(Quelle("album:${it.getString("id")}", name, "$name · ${getString(R.string.fotowidget_art_album)}"))
                }
            v.json("api/v1/geteilt").optJSONArray("alben").objekte()
                .filter { it.optInt("anzahl") > 0 && !it.optBoolean("zeitkapsel") }
                .forEach {
                    val name = it.optString("name")
                    val von = it.optString("besitzer")
                    val art = if (von.isEmpty()) {
                        getString(R.string.fotowidget_art_geteilt)
                    } else {
                        getString(R.string.fotowidget_art_geteilt_von, von)
                    }
                    liste.add(Quelle("geteilt:${it.getString("id")}", name, "$name · $art"))
                }
            v.json("api/v1/personen").optJSONArray("personen").objekte()
                .filter { it.optInt("anzahl") > 0 && it.optString("name").isNotBlank() && !it.isNull("name") }
                .forEach {
                    val name = it.optString("name").trim()
                    liste.add(Quelle("person:${it.getString("id")}", name, "$name · ${getString(R.string.fotowidget_art_person)}"))
                }
        } catch (_: Exception) {
            return listOf(liste.first()) to getString(R.string.fotowidget_kein_server)
        }
        // Sperrte die App während des Ladens, keine Namen zeigen.
        if (stand.appSperre) return listOf(liste.first()) to getString(R.string.fotowidget_wahl_gesperrt)
        return liste to null
    }

    private fun stil(): Int {
        val dunkel = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
            Configuration.UI_MODE_NIGHT_YES
        return if (dunkel) {
            android.R.style.Theme_DeviceDefault_Dialog_Alert
        } else {
            android.R.style.Theme_DeviceDefault_Light_Dialog_Alert
        }
    }

    private fun zeige() {
        val titel = if (hinweis == null) {
            getString(R.string.fotowidget_wahl)
        } else {
            "${getString(R.string.fotowidget_wahl)}\n$hinweis"
        }
        AlertDialog.Builder(this, stil())
            .setTitle(titel)
            .setItems(quellen.map { it.anzeige }.toTypedArray()) { _, i -> pruefe(quellen[i]) }
            .setOnDismissListener { if (!weiter) finish() }
            .show()
    }

    private fun pruefe(q: Quelle) {
        val art = q.kennung.substringBefore(':')
        if (art != "album" && art != "person") {
            waehle(q)
            return
        }
        weiter = true
        thread {
            val heikel = heikle(q)
            runOnUiThread {
                weiter = false
                if (isFinishing) return@runOnUiThread
                if (heikel.isEmpty()) {
                    waehle(q)
                    finish()
                } else {
                    frage(q, heikel)
                }
            }
        }
    }

    /** Was der Server unter [q] heikel findet; leer, wenn er nicht prüfen kann. */
    private fun heikle(q: Quelle): List<Heikel> = try {
        val v = Fotowidgetstand(applicationContext).verbindung() ?: throw IllegalStateException()
        val (art, kennung) = q.kennung.split(":", limit = 2)
        val d = v.schicke("api/v1/heikel", JSONObject().put(art, kennung))
        if (!d.optBoolean("geprueft")) {
            emptyList()
        } else {
            d.optJSONArray("aufnahmen").objekte().map {
                val datum = Fotowidget.datum(it.optString("aufgenommen"), resources.configuration.locales[0])
                val name = it.optString("name").takeIf { n -> n.isNotEmpty() }
                Heikel(it.getString("id"), listOfNotNull(datum, name).joinToString(" · "))
            }
        }
    } catch (_: Exception) {
        emptyList()
    }

    private fun frage(q: Quelle, heikel: List<Heikel>) {
        val gezeigt = 12
        val liste = heikel.take(gezeigt).joinToString("\n") { "• ${it.zeile}" } +
            if (heikel.size > gezeigt) "\n" + getString(R.string.fotowidget_heikel_weitere, heikel.size - gezeigt) else ""
        val text = resources.getQuantityString(R.plurals.fotowidget_heikel_text, heikel.size, heikel.size)
        var zurueck = false
        AlertDialog.Builder(this, stil())
            .setTitle(R.string.fotowidget_heikel_titel)
            .setMessage("$text\n\n$liste")
            .setPositiveButton(R.string.fotowidget_heikel_trotzdem) { _, _ ->
                weiter = true
                thread {
                    val gemerkt = trotzdem(heikel.map { it.id })
                    runOnUiThread {
                        weiter = false
                        // Ohne Antwort des Servers lieber weglassen als ungefragt zeigen.
                        waehle(q, ohne = if (gemerkt) emptyList() else heikel.map { it.id })
                        finish()
                    }
                }
            }
            .setNegativeButton(R.string.fotowidget_heikel_weglassen) { _, _ -> waehle(q, ohne = heikel.map { it.id }) }
            // Zurück zur Wahl der Quelle, sobald dieser Dialog zu ist.
            .setNeutralButton(android.R.string.cancel) { _, _ -> zurueck = true }
            .setOnDismissListener {
                when {
                    zurueck -> zeige()
                    !weiter -> finish()
                }
            }
            .show()
    }

    /** „Trotzdem“ merkt sich der Server je Foto – wie beim Teilen in der App. */
    private fun trotzdem(ids: List<String>): Boolean = try {
        val v = Fotowidgetstand(applicationContext).verbindung() ?: throw IllegalStateException()
        val am = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
            .apply { timeZone = TimeZone.getTimeZone("UTC") }
            .format(Date())
        v.schicke(
            "api/v1/befehle",
            JSONObject()
                .put("art", "trotzdemTeilen")
                .put("werte", JSONObject().put("ids", JSONArray(ids)).put("am", am)),
        )
        true
    } catch (_: Exception) {
        false
    }

    private fun waehle(q: Quelle, ohne: List<String> = emptyList()) {
        Fotowidgetstand(applicationContext).setzeQuelle(id, q.kennung, q.name, ohne)
        Fotowidget.aktualisiere(applicationContext, id)
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
    }
}
