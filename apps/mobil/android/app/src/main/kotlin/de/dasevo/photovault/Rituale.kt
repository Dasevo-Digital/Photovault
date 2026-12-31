package de.dasevo.photovault

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.activity.ComponentActivity
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationChannelCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.ParseException
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone

/**
 * Die Fotorituale (#725, lib/rituale/ritualkanal.dart): Erinnerungen zur
 * Uhrzeit und die Kamera.
 *
 * Dart plant jeden Termin einzeln (`plane`); ein wiederholter Wecker liesse
 * sich nicht für den Tag aussetzen, an dem schon ein Foto im Album liegt.
 * Der Plan liegt in den SharedPreferences: Nach einem Neustart des Telefons
 * stellt [RitualWecker] die Wecker daraus wieder, nach einem Wechsel der
 * Zeitzone oder der Uhr aus Tag und Uhrzeit neu gerechnet. Ein Wecker zeigt
 * die Mitteilung; ein Tipp darauf merkt sich das Album ([RitualOeffner]),
 * und Dart holt es mit `offen` ab.
 *
 * Inexakte Wecker (`setAndAllowWhileIdle`): Für eine Erinnerung genügt es,
 * wenn sie ein paar Minuten später kommt, und die App braucht dafür keine
 * Erlaubnis für genaue Wecker.
 */
object Rituale {
    private const val KANAL = "rituale"
    private const val MARKE = "ritual"
    private const val AKTION = "de.dasevo.photovault.RITUAL"
    private const val ABLAGE = "rituale"

    private var kanal: MethodChannel? = null
    private var offen: String? = null
    /** Für eigene Schlüssel je Anfrage: Ein zweiter Tipp ersetzte sonst die erste Antwort. */
    private var anfragen = 0

    fun verbinde(activity: ComponentActivity, engine: FlutterEngine) {
        kanal = MethodChannel(engine.dartExecutor.binaryMessenger, "de.dasevo.photovault/rituale")
            .apply {
                setMethodCallHandler { aufruf, antwort ->
                    val c = activity.applicationContext
                    when (aufruf.method) {
                        "plane" -> {
                            plane(
                                c,
                                karten(aufruf.argument<List<Any?>>("erinnerungen")),
                                karten(aufruf.argument<List<Any?>>("zurueck")),
                            )
                            antwort.success(null)
                        }
                        "erlaubt" -> antwort.success(erlaubt(c))
                        "erlaube" -> erlaube(
                            activity,
                            aufruf.argument<Boolean>("einstellungen") == true,
                            antwort,
                        )
                        "offen" -> {
                            antwort.success(offen)
                            offen = null
                        }
                        "aufnehmen" -> nimmAuf(activity, antwort)
                        else -> antwort.notImplemented()
                    }
                }
            }
    }

    /** Ein Tipp auf die Mitteilung (RitualOeffner). */
    fun merke(album: String) {
        offen = album
        Handler(Looper.getMainLooper()).post { kanal?.invokeMethod("neu", null) }
    }

    @Suppress("UNCHECKED_CAST")
    private fun karten(liste: List<Any?>?): List<Map<String, Any?>> =
        liste.orEmpty().mapNotNull { it as? Map<String, Any?> }

    private fun ablage(c: Context) = c.getSharedPreferences(ABLAGE, Context.MODE_PRIVATE)

    private fun gelesen(c: Context): List<JSONObject> {
        val roh = ablage(c).getString("plan", null) ?: return emptyList()
        return try {
            val a = JSONArray(roh)
            (0 until a.length()).map { a.getJSONObject(it) }
        } catch (_: org.json.JSONException) {
            emptyList()
        }
    }

    private fun schreibe(c: Context, plan: List<JSONObject>) {
        ablage(c).edit().putString("plan", JSONArray(plan).toString()).apply()
    }

    private fun wecker(c: Context, nummer: Int, flags: Int): PendingIntent? =
        PendingIntent.getBroadcast(
            c,
            nummer,
            Intent(c, RitualWecker::class.java).setAction(AKTION).putExtra("nummer", nummer),
            flags or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun stelle(c: Context, e: JSONObject) {
        val am = c.getSystemService(AlarmManager::class.java) ?: return
        val pi = wecker(c, e.getInt("nummer"), PendingIntent.FLAG_UPDATE_CURRENT) ?: return
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.getLong("zeit"), pi)
    }

    private fun streiche(c: Context, nummer: Int) {
        val pi = wecker(c, nummer, PendingIntent.FLAG_NO_CREATE) ?: return
        c.getSystemService(AlarmManager::class.java)?.cancel(pi)
        pi.cancel()
    }

    private fun plane(
        c: Context,
        erinnerungen: List<Map<String, Any?>>,
        zurueck: List<Map<String, Any?>>,
    ) {
        val neu = erinnerungen.mapNotNull { m ->
            val nummer = (m["nummer"] as? Number)?.toInt() ?: return@mapNotNull null
            val zeit = (m["zeit"] as? Number)?.toLong() ?: return@mapNotNull null
            val album = m["album"] as? String ?: return@mapNotNull null
            JSONObject()
                .put("nummer", nummer)
                .put("zeit", zeit)
                .put("ortszeit", m["ortszeit"] as? String ?: "")
                .put("album", album)
                .put("titel", m["titel"] as? String ?: "")
                .put("text", m["text"] as? String ?: "")
                // Auch hier aus der Ortszeit in der Zone des Systems: So
                // rechnen Planen und Neustellen ([stelleWieder]) gleich.
                .also { e -> zeitIn(e, TimeZone.getDefault())?.let { e.put("zeit", it) } }
        }
        val bleibt = neu.map { it.getInt("nummer") }.toSet()
        for (alt in gelesen(c)) {
            val n = alt.getInt("nummer")
            if (n !in bleibt) streiche(c, n)
        }
        schreibe(c, neu)
        for (e in neu) stelle(c, e)
        // Vom Tag ist schon ein Foto da: Die gezeigte Mitteilung verschwindet.
        val nm = NotificationManagerCompat.from(c)
        for (z in zurueck) {
            (z["nummer"] as? Number)?.toInt()?.let { nm.cancel(MARKE, it) }
        }
    }

    /**
     * Nach einem Neustart oder Update sind die Wecker weg; nach einem Wechsel
     * der Zeitzone oder der Uhr stehen sie falsch. Ein Wecker ist ein fester
     * Zeitpunkt, die Erinnerung gilt aber zur Uhrzeit dort, wo das Telefon
     * gerade ist (wie unter iOS): Ein Ritual um 10 Uhr kam nach dem Flug von
     * Berlin nach New York sonst um 4 Uhr. Darum wird hier jeder Termin aus
     * seiner Ortszeit in [zone] neu gerechnet; was danach schon vorbei ist,
     * fällt weg.
     */
    fun stelleWieder(c: Context, zone: TimeZone = TimeZone.getDefault()) {
        val jetzt = System.currentTimeMillis()
        val (plan, vorbei) = gelesen(c)
            .onEach { e -> zeitIn(e, zone)?.let { e.put("zeit", it) } }
            .partition { it.getLong("zeit") > jetzt }
        for (e in vorbei) streiche(c, e.getInt("nummer"))
        schreibe(c, plan)
        for (e in plan) stelle(c, e)
    }

    /**
     * Der Termin [e] in [zone], aus Tag und Uhrzeit ohne Zone; `null` ohne
     * Ortszeit (ein Plan von vor dieser Fassung – den plant Dart beim
     * nächsten Öffnen neu). Eine Uhrzeit, die es am Tag der Umstellung auf
     * die Sommerzeit nicht gibt, rückt nach vorn.
     */
    private fun zeitIn(e: JSONObject, zone: TimeZone): Long? {
        val ort = e.optString("ortszeit").takeIf { it.isNotEmpty() } ?: return null
        return try {
            SimpleDateFormat("yyyy-MM-dd'T'HH:mm", Locale.US)
                .apply { timeZone = zone }
                .parse(ort)
                ?.time
        } catch (_: ParseException) {
            null
        }
    }

    /** Der Wecker eines Termins: die Mitteilung zeigen, ohne Foto. */
    fun zeige(c: Context, nummer: Int) {
        val plan = gelesen(c)
        val e = plan.firstOrNull { it.getInt("nummer") == nummer } ?: return
        schreibe(c, plan.filter { it.getInt("nummer") != nummer })
        val nm = NotificationManagerCompat.from(c)
        nm.createNotificationChannel(
            NotificationChannelCompat.Builder(KANAL, NotificationManagerCompat.IMPORTANCE_DEFAULT)
                .setName(c.getString(R.string.rituale_kanal))
                .setDescription(c.getString(R.string.rituale_kanal_beschreibung))
                .build(),
        )
        val oeffnen = PendingIntent.getActivity(
            c,
            nummer,
            Intent(c, RitualOeffner::class.java)
                .putExtra("album", e.getString("album"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val icon = c.applicationInfo.icon.takeIf { it != 0 } ?: android.R.drawable.ic_dialog_info
        val meldung = NotificationCompat.Builder(c, KANAL)
            .setSmallIcon(icon)
            .setContentTitle(e.optString("titel"))
            .setContentText(e.optString("text"))
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(oeffnen)
            .build()
        try {
            nm.notify(MARKE, nummer, meldung)
        } catch (_: SecurityException) {
            // Ab Android 13 ohne Erlaubnis für Mitteilungen.
        }
    }

    private fun erlaubt(c: Context): Boolean {
        val nm = NotificationManagerCompat.from(c)
        if (!nm.areNotificationsEnabled()) return false
        val k = nm.getNotificationChannelCompat(KANAL) ?: return true
        return k.importance != NotificationManagerCompat.IMPORTANCE_NONE
    }

    /**
     * Die kleinste eigene Frage nach den Mitteilungen: ab Android 13 die
     * Erlaubnis POST_NOTIFICATIONS. Fragt das System nicht mehr (abgelehnt,
     * oder vor 13 in den Einstellungen ausgeschaltet), öffnen mit
     * [einstellungen] die Einstellungen der App für Mitteilungen.
     */
    private fun erlaube(activity: ComponentActivity, einstellungen: Boolean, antwort: MethodChannel.Result) {
        val c = activity.applicationContext
        if (erlaubt(c)) {
            antwort.success(true)
            return
        }
        val recht = Manifest.permission.POST_NOTIFICATIONS
        val kannFragen = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(c, recht) != PackageManager.PERMISSION_GRANTED &&
            (!ablage(c).getBoolean("gefragt", false) ||
                ActivityCompat.shouldShowRequestPermissionRationale(activity, recht))
        if (!kannFragen) {
            if (einstellungen) oeffneEinstellungen(activity)
            antwort.success(false)
            return
        }
        ablage(c).edit().putBoolean("gefragt", true).apply()
        anfragen += 1
        lateinit var frage: ActivityResultLauncher<String>
        frage = activity.activityResultRegistry.register(
            "ritual-erlaubnis-$anfragen",
            ActivityResultContracts.RequestPermission(),
        ) { ja ->
            frage.unregister()
            antwort.success(ja && erlaubt(c))
        }
        frage.launch(recht)
    }

    private fun oeffneEinstellungen(activity: Activity) {
        val absicht = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
        } else {
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:${activity.packageName}"),
            )
        }
        try {
            activity.startActivity(absicht)
        } catch (_: ActivityNotFoundException) {
            // Manche Hersteller haben die Seite nicht.
        }
    }

    /**
     * Die Kamera des Systems, ohne Vorlage: Sie legt das Foto in eine Datei
     * im Zwischenspeicher der App, die Dart danach in die Mediathek legt.
     * Ohne Recht CAMERA im Manifest braucht ACTION_IMAGE_CAPTURE keine
     * Erlaubnis.
     *
     * Antwortet mit `pfad` (`null` nach Abbruch) und `bildschirmAus`: ob
     * der Bildschirm ausging, solange die Kamera offen war (#746). Die
     * Kamera ist eine fremde Activity; die App-Sperre sieht nur, dass die
     * App weg war, und zählt das Foto nur dann nicht als Abwesenheit, wenn
     * dazwischen niemand das Telefon gesperrt hat.
     */
    private fun nimmAuf(activity: ComponentActivity, antwort: MethodChannel.Result) {
        val ordner = File(activity.cacheDir, "ritualkamera").apply { mkdirs() }
        val datei = File(ordner, "ritual-${System.currentTimeMillis()}.jpg")
        val uri = try {
            FileProvider.getUriForFile(activity, "${activity.packageName}.ritualkamera", datei)
        } catch (f: IllegalArgumentException) {
            antwort.error("schreiben", f.message, null)
            return
        }
        val c = activity.applicationContext
        var bildschirmAus = false
        val aus = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                bildschirmAus = true
            }
        }
        // Eine Meldung des Systems: Sie kommt auch ohne Export an.
        ContextCompat.registerReceiver(
            c,
            aus,
            IntentFilter(Intent.ACTION_SCREEN_OFF),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
        fun hoereNichtMehr() {
            try {
                c.unregisterReceiver(aus)
            } catch (_: IllegalArgumentException) {
                // Schon abgemeldet.
            }
        }
        anfragen += 1
        lateinit var kamera: ActivityResultLauncher<Uri>
        kamera = activity.activityResultRegistry.register(
            "ritual-kamera-$anfragen",
            ActivityResultContracts.TakePicture(),
        ) { ok ->
            kamera.unregister()
            hoereNichtMehr()
            val pfad = if (ok && datei.length() > 0) {
                datei.path
            } else {
                datei.delete()
                null
            }
            antwort.success(mapOf("pfad" to pfad, "bildschirmAus" to bildschirmAus))
        }
        try {
            kamera.launch(uri)
        } catch (_: ActivityNotFoundException) {
            kamera.unregister()
            hoereNichtMehr()
            antwort.error("keineKamera", null, null)
        }
    }
}

/**
 * Die Wecker der Rituale – und nach Neustart oder Update, nach einem Wechsel
 * der Zeitzone oder der Uhr stellt er sie neu.
 */
class RitualWecker : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val c = context.applicationContext
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            -> Rituale.stelleWieder(c)
            // Die neue Zone steht in der Absicht („time-zone“); unbekannt
            // liefert getTimeZone GMT, dann gilt die des Systems.
            Intent.ACTION_TIMEZONE_CHANGED -> Rituale.stelleWieder(
                c,
                intent.getStringExtra("time-zone")
                    ?.let { id -> TimeZone.getTimeZone(id).takeIf { it.id == id } }
                    ?: TimeZone.getDefault(),
            )
            else -> {
                val nummer = intent.getIntExtra("nummer", -1)
                if (nummer >= 0) Rituale.zeige(c, nummer)
            }
        }
    }
}

/**
 * Ein Tipp auf die Erinnerung: merkt sich das Album und holt die App nach
 * vorn – wie FotowidgetOeffner, damit keine zweite Engine entsteht.
 */
class RitualOeffner : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent?.getStringExtra("album")?.takeIf { it.isNotEmpty() }?.let(Rituale::merke)
        packageManager.getLaunchIntentForPackage(packageName)?.let {
            it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
            startActivity(it)
        }
        finish()
    }
}

/** Die Datei, in die die Kamera des Systems das Foto eines Rituals legt. */
class Ritualkameradatei : FileProvider()
