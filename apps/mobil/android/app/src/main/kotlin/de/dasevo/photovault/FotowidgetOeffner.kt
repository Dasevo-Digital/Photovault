package de.dasevo.photovault

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Ein Tipp auf das Widget „Fotos aus …“ (#701): merkt sich das Foto und
 * holt die App nach vorn, wie das Symbol auf dem Startbildschirm.
 *
 * Nicht gleich MainActivity: Sie hat keine Aufgabenverwandtschaft
 * (taskAffinity=""), ein Start mit eigenem Intent legte sonst eine zweite
 * App mit einer zweiten Flutter-Engine an. Den Intent des Startsymbols
 * dagegen führt Android zur laufenden App zurück.
 */
class FotowidgetOeffner : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val aufnahme = intent?.getStringExtra("aufnahme")
        if (!aufnahme.isNullOrEmpty()) {
            Fotowidget.merkeZiel(aufnahme, intent?.getStringExtra("geteilt"))
        }
        packageManager.getLaunchIntentForPackage(packageName)?.let {
            it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
            startActivity(it)
        }
        finish()
    }
}
