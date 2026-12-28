package de.dasevo.photovault

import android.app.Application
import android.app.NotificationManager
import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.core.app.NotificationCompat
import androidx.work.WorkInfo
import androidx.work.WorkManager
import dev.fluttercommunity.workmanager.PAYLOAD_PREFIX

/** Die App: richtet beim Start des Prozesses [Sicherungsmeldung] ein. */
class PhotoVaultApp : Application() {
    override fun onCreate() {
        super.onCreate()
        Sicherungsmeldung.beobachte(this)
    }
}

/**
 * Zeigt in der Benachrichtigung des Vordergrunddiensts, wie weit die
 * Sicherung ist (#710): Gesamtstand, Datei mit Prozent und Geschwindigkeit
 * und einen Balken für die Datei.
 *
 * Die Aufgabe läuft in der Engine von WorkManager, ohne eigenen Kanal zur
 * App. Sie meldet ihren Stand darum als Fortschritt von WorkManager
 * (`reportProgress` in hintergrund.dart), und dieser Beobachter im Prozess
 * schreibt ihn in die Benachrichtigung, die das Plugin für den Dienst
 * angelegt hat: dieselbe Nummer, derselbe Kanal. Das Plugin selbst kennt
 * nur einen festen Text.
 */
object Sicherungsmeldung {
    /** Wie `_uebergabe` und `_benachrichtigung` in hintergrund.dart. */
    private const val UEBERGABE = "de.dasevo.photovault.sicherung.weiter"
    private const val NUMMER = 7100
    private const val KANAL = "sicherung"

    private var gezeigt = false

    fun beobachte(context: Context) {
        val app = context.applicationContext
        // LiveData nimmt Beobachter nur auf dem Hauptthread an.
        Handler(Looper.getMainLooper()).post {
            WorkManager.getInstance(app)
                .getWorkInfosForUniqueWorkLiveData(UEBERGABE)
                .observeForever { infos -> zeige(app, infos.orEmpty()) }
        }
    }

    private fun zeige(context: Context, infos: List<WorkInfo>) {
        val nm = context.getSystemService(NotificationManager::class.java) ?: return
        val lauf = infos.firstOrNull { it.state == WorkInfo.State.RUNNING }
        if (lauf == null) {
            // Kam die letzte Meldung erst nach dem Ende an, stünde sie sonst
            // ohne Dienst da.
            if (gezeigt) nm.cancel(NUMMER)
            gezeigt = false
            return
        }
        val stand = lauf.progress
        val text = stand.getString("${PAYLOAD_PREFIX}text") ?: return
        val titel = stand.getString("${PAYLOAD_PREFIX}titel")
        val prozent = stand.getInt("${PAYLOAD_PREFIX}prozent", -1)
        val meldung =
            NotificationCompat.Builder(context, KANAL)
                .setContentTitle(titel)
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                // Einfarbig (#731): Das farbige, adaptive Startsymbol zeigt
                // Android in der Statusleiste als weisse Fläche.
                .setSmallIcon(R.drawable.ic_benachrichtigung)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setSilent(true)
                .setProgress(100, prozent.coerceIn(0, 100), prozent < 0)
                .build()
        try {
            nm.notify(NUMMER, meldung)
            gezeigt = true
        } catch (_: SecurityException) {
            // Ohne Erlaubnis für Benachrichtigungen bleibt es beim Text
            // des Plugins. Die App fragt beim Einschalten danach und zeigt
            // in der Sicherung einen Hinweis, solange sie fehlt (#731).
        }
    }
}
