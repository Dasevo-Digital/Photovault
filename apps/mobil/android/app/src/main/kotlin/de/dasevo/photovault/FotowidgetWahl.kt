package de.dasevo.photovault

import android.app.Activity
import android.app.AlertDialog
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import de.dasevo.photovault.Fotowidget.Companion.objekte
import kotlin.concurrent.thread

/**
 * Die Wahl der Quelle beim Hinzufügen des Widgets „Fotos aus …“ (#701) –
 * und später über „Widget anpassen“: „Vor x Jahren“, ein Album, ein
 * geteiltes Album oder eine Person, vom Server gelesen.
 *
 * Ist die App-Sperre an, gibt es nur „Vor x Jahren“: Die Liste stünde
 * sonst ohne Entsperren der App da, mit den Namen von Alben und Personen.
 */
class FotowidgetWahl : Activity() {
    private var id = AppWidgetManager.INVALID_APPWIDGET_ID

    // In der Sprache der App (#733) wie das Widget selbst.
    override fun attachBaseContext(neu: Context) {
        super.attachBaseContext(Sprachwahl.kontext(neu))
    }

    private class Quelle(val kennung: String, val name: String, val anzeige: String)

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
            runOnUiThread { if (!isFinishing) zeige(quellen, hinweis) }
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

    private fun zeige(quellen: List<Quelle>, hinweis: String?) {
        val dunkel = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
            Configuration.UI_MODE_NIGHT_YES
        val stil = if (dunkel) {
            android.R.style.Theme_DeviceDefault_Dialog_Alert
        } else {
            android.R.style.Theme_DeviceDefault_Light_Dialog_Alert
        }
        val titel = if (hinweis == null) {
            getString(R.string.fotowidget_wahl)
        } else {
            "${getString(R.string.fotowidget_wahl)}\n$hinweis"
        }
        AlertDialog.Builder(this, stil)
            .setTitle(titel)
            .setItems(quellen.map { it.anzeige }.toTypedArray()) { _, i -> waehle(quellen[i]) }
            .setOnDismissListener { finish() }
            .show()
    }

    private fun waehle(q: Quelle) {
        Fotowidgetstand(applicationContext).setzeQuelle(id, q.kennung, q.name)
        Fotowidget.aktualisiere(applicationContext, id)
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
    }
}
