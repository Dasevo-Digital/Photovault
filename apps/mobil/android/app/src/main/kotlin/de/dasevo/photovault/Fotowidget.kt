package de.dasevo.photovault

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.View
import android.widget.RemoteViews
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayInputStream
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.text.DateFormat
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Das Widget „Fotos aus …“ (#701): ein Foto aus einer Quelle, die man
 * beim Hinzufügen wählt (FotowidgetWahl) – von heute vor ein paar Jahren,
 * aus einem Album, einem geteilten Album oder von einer Person. Wie das
 * Widget unter iOS (ios/Erinnerung).
 *
 * Es holt das Bild selbst vom Server, mit der Verbindung, die die App ihm
 * hinlegt (Gemeinsam.setze in lib/gemeinsam.dart, [Fotowidgetstand]).
 * Gesperrte Fotos liefert der Server in keiner dieser Listen. Ohne Netz
 * bleibt das zuletzt geladene stehen. Alle drei Stunden ein anderes
 * (updatePeriodMillis in res/xml/fotowidget.xml).
 *
 * Ist die App-Sperre an – oder hat die App ihren Zustand noch nie gesagt –,
 * zeigt es nur ein Schloss und fragt den Server gar nicht erst (#467).
 *
 * Ein Tipp öffnet das Foto in der App (FotowidgetOeffner, lib/widgetziel.dart).
 */
class Fotowidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val fertig = goAsync()
        val c = context.applicationContext
        reihe.execute {
            try {
                ids.forEach { zeichne(c, it) }
            } finally {
                fertig.finish()
            }
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        optionen: Bundle,
    ) {
        onUpdate(context, manager, intArrayOf(id))
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        val stand = Fotowidgetstand(context.applicationContext)
        ids.forEach { stand.vergiss(it) }
    }

    /** Was das Widget zeigt. */
    data class Eintrag(
        val titel: String,
        val unterzeile: String? = null,
        val bild: Bitmap? = null,
        val aufnahme: String? = null,
        val geteilt: String? = null,
        val gesperrt: Boolean = false,
    )

    /** Ein Foto der Quelle samt dem, was darüber steht. */
    private class Wahl(val foto: JSONObject, val titel: String, val geteilt: String? = null)

    /** Kein Netz, Server weg: Das letzte Bild bleibt stehen. */
    private class NichtErreichbar : Exception()

    /** Die Quelle gibt es nicht mehr, oder sie ist leer. */
    private class Leer(val text: String) : Exception()

    companion object {
        /** Ein Lauf nach dem anderen – sonst zeichnen zwei dasselbe Widget. */
        private val reihe = Executors.newSingleThreadExecutor()

        /** Wie oft das Foto wechselt, in Stunden. */
        private const val WECHSEL = 3

        private var kanal: MethodChannel? = null

        @Volatile
        private var ziel: Map<String, String>? = null

        /** Zeichnet alle Widgets neu – nach Anmelden, Abmelden, App-Sperre. */
        fun aktualisiereAlle(context: Context) {
            val c = context.applicationContext
            val ids = AppWidgetManager.getInstance(c)
                .getAppWidgetIds(ComponentName(c, Fotowidget::class.java))
            reihe.execute { ids.forEach { zeichne(c, it) } }
        }

        fun aktualisiere(context: Context, id: Int) {
            val c = context.applicationContext
            reihe.execute { zeichne(c, id) }
        }

        /** Verbindung und App-Sperre von der App (Kanal `gemeinsam`). */
        fun gemeinsam(context: Context, aufruf: MethodCall) {
            val c = context.applicationContext
            val methode = aufruf.method
            // argument() wirft, wenn die Werte keine Map sind (appSperre).
            val server = if (methode == "setze") aufruf.argument<String>("server") else null
            val token = if (methode == "setze") aufruf.argument<String>("token") else null
            val sperre = aufruf.arguments == true
            val sprache = if (methode == "sprache") aufruf.arguments as? String else null
            val ids = AppWidgetManager.getInstance(c)
                .getAppWidgetIds(ComponentName(c, Fotowidget::class.java))
            reihe.execute {
                val stand = Fotowidgetstand(c)
                when (methode) {
                    "setze" -> stand.setzeVerbindung(server, token)
                    "loesche" -> stand.setzeVerbindung(null, null)
                    "appSperre" -> stand.setzeAppSperre(sperre)
                    // Die App sagt sie bei jedem Start; neu gezeichnet wird
                    // nur, wenn sie sich geändert hat (#733).
                    "sprache" -> if (!stand.setzeSprache(sprache)) return@execute
                }
                ids.forEach { zeichne(c, it) }
            }
        }

        /** Der Kanal, über den die App das getippte Foto abholt. */
        fun verbinde(engine: FlutterEngine) {
            kanal = MethodChannel(engine.dartExecutor.binaryMessenger, "de.dasevo.photovault/widgetziel")
                .apply {
                    setMethodCallHandler { aufruf, antwort ->
                        when (aufruf.method) {
                            "offen" -> {
                                antwort.success(ziel)
                                ziel = null
                            }
                            else -> antwort.notImplemented()
                        }
                    }
                }
        }

        /** Merkt sich das getippte Foto (FotowidgetOeffner). */
        fun merkeZiel(aufnahme: String, geteilt: String?) {
            ziel = buildMap {
                put("id", aufnahme)
                if (!geteilt.isNullOrEmpty()) put("geteilt", geteilt)
            }
            Handler(Looper.getMainLooper()).post { kanal?.invokeMethod("neu", null) }
        }

        private fun zeichne(context: Context, id: Int) {
            val manager = AppWidgetManager.getInstance(context)
            val stand = Fotowidgetstand(context)
            // Die Texte in der Sprache der App (#733), nicht in der ersten
            // des Telefons.
            val t = Sprachwahl.kontext(context)
            val v = stand.verbindung()
            val eintrag = when {
                v == null -> {
                    stand.leereBilder()
                    Eintrag("Photo Vault", t.getString(R.string.fotowidget_anmelden))
                }
                stand.appSperre -> {
                    stand.leereBilder()
                    gesperrt(t)
                }
                else -> lade(t, v, stand.quelle(id), stand.ohne(id), kante(context, manager, id))
                    ?.let { e ->
                        // Während des Ladens eingeschaltet.
                        if (stand.appSperre) {
                            stand.leereBilder()
                            gesperrt(t)
                        } else {
                            if (e.bild != null) stand.merke(id, e)
                            e
                        }
                    }
                    ?: stand.letztes(id)
                    ?: Eintrag("Photo Vault", t.getString(R.string.fotowidget_kein_server))
            }
            manager.updateAppWidget(id, ansicht(context, id, eintrag))
        }

        private fun gesperrt(context: Context) =
            Eintrag(context.getString(R.string.fotowidget_gesperrt), gesperrt = true)

        /** Die längere Kante des Widgets in Pixeln, für das Verkleinern. */
        private fun kante(context: Context, manager: AppWidgetManager, id: Int): Int {
            val o = manager.getAppWidgetOptions(id)
            val dp = maxOf(
                o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH),
                o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT),
            ).takeIf { it > 0 } ?: 250
            return (dp * context.resources.displayMetrics.density).toInt().coerceIn(300, 1000)
        }

        private fun ansicht(context: Context, id: Int, e: Eintrag): RemoteViews {
            val r = RemoteViews(context.packageName, R.layout.fotowidget)
            if (e.bild != null) {
                r.setImageViewBitmap(R.id.fotowidget_bild, e.bild)
                r.setViewVisibility(R.id.fotowidget_bild, View.VISIBLE)
                r.setViewVisibility(R.id.fotowidget_verlauf, View.VISIBLE)
            } else {
                r.setViewVisibility(R.id.fotowidget_bild, View.GONE)
                r.setViewVisibility(R.id.fotowidget_verlauf, View.GONE)
            }
            r.setViewVisibility(R.id.fotowidget_schloss, if (e.gesperrt) View.VISIBLE else View.GONE)
            r.setTextViewText(R.id.fotowidget_titel, e.titel)
            r.setTextViewText(R.id.fotowidget_unterzeile, e.unterzeile ?: "")
            r.setViewVisibility(
                R.id.fotowidget_unterzeile,
                if (e.unterzeile.isNullOrEmpty()) View.GONE else View.VISIBLE,
            )
            val oeffnen = Intent(context, FotowidgetOeffner::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (!e.gesperrt && e.aufnahme != null) {
                oeffnen.putExtra("aufnahme", e.aufnahme).putExtra("geteilt", e.geteilt)
            }
            r.setOnClickPendingIntent(
                R.id.fotowidget_wurzel,
                PendingIntent.getActivity(
                    context,
                    id,
                    oeffnen,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            return r
        }

        /**
         * Das Foto der Quelle; `null` ohne Netz oder Server. [context] trägt
         * die Sprache der Texte ([Sprachwahl.kontext]).
         */
        private fun lade(context: Context, v: Verbindung, quelle: String, ohne: Set<String>, kante: Int): Eintrag? {
            val wahl = try {
                waehle(context, v, quelle, ohne)
            } catch (l: Leer) {
                return Eintrag(l.text)
            } catch (_: Exception) {
                return null
            }
            val id = wahl.foto.getString("id")
            val pfad = if (wahl.geteilt != null) {
                "api/v1/geteilt/${kodiert(wahl.geteilt)}/aufnahmen/${kodiert(id)}"
            } else {
                "api/v1/aufnahmen/${kodiert(id)}"
            }
            val bild = listOf("ansicht", "miniatur").firstNotNullOfOrNull { art ->
                v.bytes("$pfad/$art")?.let { verkleinert(it, kante) }
            } ?: return null
            return Eintrag(
                titel = wahl.titel,
                unterzeile = datum(wahl.foto.optString("aufgenommen"), context.resources.configuration.locales[0]),
                bild = bild,
                aufnahme = id,
                geteilt = wahl.geteilt,
            )
        }

        /** [ohne]: bei der Wahl der Quelle weggelassen, weil heikel (#727). */
        private fun waehle(context: Context, v: Verbindung, quelle: String, ohne: Set<String>): Wahl {
            val jetzt = Calendar.getInstance()
            val fach = ((jetzt.get(Calendar.DAY_OF_YEAR) - 1) * 24 + jetzt.get(Calendar.HOUR_OF_DAY)) / WECHSEL
            // Gestreut statt der Reihe nach: Nachbarn im Album sehen sich oft ähnlich.
            fun <T> an(liste: List<T>): T = liste[((fach.toLong() * 2_654_435_761L) % liste.size).toInt()]

            val teile = quelle.split(":", limit = 2)
            val art = teile[0]
            val kennung = teile.getOrNull(1)?.takeIf { it.isNotEmpty() }
            if (kennung == null || art !in setOf("album", "geteilt", "person")) {
                val e = v.json("api/v1/erinnerungen")
                val fotos = mutableListOf<Pair<Int, JSONObject>>()
                e.optJSONArray("gruppen").objekte().forEach { g ->
                    g.optJSONArray("aufnahmen").objekte()
                        .filter { it.optString("art") == "bild" }
                        .forEach { fotos.add(g.optInt("jahreHer") to it) }
                }
                if (fotos.isEmpty()) throw Leer(context.getString(R.string.fotowidget_keine_erinnerung))
                val (jahre, foto) = an(fotos)
                return Wahl(foto, context.resources.getQuantityString(R.plurals.fotowidget_vor_jahren, jahre, jahre))
            }
            val pfad = when (art) {
                "album" -> "api/v1/alben/"
                "geteilt" -> "api/v1/geteilt/"
                else -> "api/v1/personen/"
            } + kodiert(kennung)
            val i = try {
                v.json(pfad)
            } catch (_: Weg) {
                throw Leer(context.getString(R.string.fotowidget_weg))
            }
            val name = (i.optJSONObject("album") ?: i.optJSONObject("person"))
                ?.optString("name")?.takeIf { it.isNotEmpty() } ?: Fotowidgetstand(context).name(quelle)
            val fotos = i.optJSONArray("aufnahmen").objekte()
                .filter { it.optString("art") == "bild" && it.optString("id") !in ohne }
            if (fotos.isEmpty()) throw Leer(name)
            return Wahl(an(fotos), name, geteilt = kennung.takeIf { art == "geteilt" })
        }

        /** Aufs Widget verkleinert und richtig herum. */
        private fun verkleinert(daten: ByteArray, kante: Int): Bitmap? {
            val masse = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(daten, 0, daten.size, masse)
            if (masse.outWidth <= 0 || masse.outHeight <= 0) return null
            var faktor = 1
            while (maxOf(masse.outWidth, masse.outHeight) / (faktor * 2) >= kante) faktor *= 2
            var b = BitmapFactory.decodeByteArray(
                daten,
                0,
                daten.size,
                BitmapFactory.Options().apply { inSampleSize = faktor },
            ) ?: return null
            val laenger = maxOf(b.width, b.height)
            if (laenger > kante * 3 / 2) {
                val f = kante.toFloat() / laenger
                b = Bitmap.createScaledBitmap(b, (b.width * f).toInt(), (b.height * f).toInt(), true)
            }
            val grad = try {
                when (
                    ExifInterface(ByteArrayInputStream(daten))
                        .getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
                ) {
                    ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                    ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                    ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                    else -> 0f
                }
            } catch (_: Exception) {
                0f
            }
            if (grad == 0f) return b
            return Bitmap.createBitmap(b, 0, 0, b.width, b.height, Matrix().apply { postRotate(grad) }, true)
        }

        /**
         * Der Server schreibt die Ortszeit der Aufnahme ohne Zone
         * („2023-10-19T14:30:00.000“) – die ersten 19 Zeichen genügen.
         */
        fun datum(iso: String, sprache: Locale): String? = try {
            SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).parse(iso.take(19))
                ?.let { DateFormat.getDateInstance(DateFormat.LONG, sprache).format(it) }
        } catch (_: Exception) {
            null
        }

        fun kodiert(s: String): String = URLEncoder.encode(s, "UTF-8").replace("+", "%20")

        fun JSONArray?.objekte(): List<JSONObject> =
            if (this == null) emptyList() else (0 until length()).mapNotNull { optJSONObject(it) }
    }
}

/** 404: Album gelöscht, Teilung beendet, Person zusammengelegt. */
class Weg : Exception()

/** Server und Token dieses Telefons – wie die App sie hat. */
class Verbindung(private val server: String, private val token: String) {
    private fun oeffne(pfad: String): HttpURLConnection {
        val basis = if (server.endsWith("/")) server else "$server/"
        return (URL(basis + pfad.removePrefix("/")).openConnection() as HttpURLConnection).apply {
            connectTimeout = 8_000
            readTimeout = 15_000
            setRequestProperty("Authorization", "Bearer $token")
        }
    }

    /** Wirft [Weg] bei 404, sonst bei jedem Fehler eine andere Ausnahme. */
    fun json(pfad: String): JSONObject {
        val c = oeffne(pfad)
        try {
            val status = c.responseCode
            if (status == 404) throw Weg()
            if (status != 200) throw IllegalStateException("HTTP $status")
            return JSONObject(c.inputStream.bufferedReader().use { it.readText() })
        } finally {
            c.disconnect()
        }
    }

    /** Ein POST mit JSON; wirft [Weg] bei 404, sonst bei jedem Fehler eine andere Ausnahme. */
    fun schicke(pfad: String, inhalt: JSONObject): JSONObject {
        val c = oeffne(pfad)
        try {
            c.requestMethod = "POST"
            c.doOutput = true
            c.setRequestProperty("Content-Type", "application/json")
            c.outputStream.use { it.write(inhalt.toString().toByteArray(Charsets.UTF_8)) }
            val status = c.responseCode
            if (status == 404) throw Weg()
            if (status !in 200..299) throw IllegalStateException("HTTP $status")
            val text = c.inputStream.bufferedReader().use { it.readText() }
            return if (text.isBlank()) JSONObject() else JSONObject(text)
        } finally {
            c.disconnect()
        }
    }

    fun bytes(pfad: String): ByteArray? = try {
        val c = oeffne(pfad)
        try {
            if (c.responseCode == 200) c.inputStream.use { it.readBytes() } else null
        } finally {
            c.disconnect()
        }
    } catch (_: Exception) {
        null
    }
}

/**
 * Was das Widget sich merkt, unter `no_backup` – wie die Kopie der
 * Bibliothek gehört das Token nicht ins Backup (#595): die Verbindung, die
 * App-Sperre, je Widget die Quelle und das zuletzt gezeigte Foto.
 */
class Fotowidgetstand(context: Context) {
    private val ordner = File(context.noBackupFilesDir, "fotowidget").apply { mkdirs() }

    fun verbindung(): Verbindung? = try {
        val j = JSONObject(File(ordner, "verbindung.json").readText())
        Verbindung(j.getString("server"), j.getString("token"))
    } catch (_: Exception) {
        null
    }

    fun setzeVerbindung(server: String?, token: String?) {
        val f = File(ordner, "verbindung.json")
        if (server.isNullOrEmpty() || token.isNullOrEmpty()) {
            f.delete()
            leereBilder()
        } else {
            f.writeText(JSONObject().put("server", server).put("token", token).toString())
        }
    }

    /** An, solange die App es nicht anders gesagt hat: lieber ein Schloss zu viel. */
    val appSperre: Boolean
        get() = try {
            File(ordner, "sperre").readText().trim() != "aus"
        } catch (_: Exception) {
            true
        }

    /** Die Sprache aus den Einstellungen der App (#733); `null`: automatisch. */
    val sprache: String?
        get() = try {
            File(ordner, "sprache").readText().trim().takeIf { it.isNotEmpty() }
        } catch (_: Exception) {
            null
        }

    /** Ob sie sich damit geändert hat. */
    fun setzeSprache(s: String?): Boolean {
        if (s == sprache) return false
        val f = File(ordner, "sprache")
        if (s.isNullOrEmpty()) f.delete() else f.writeText(s)
        return true
    }

    fun setzeAppSperre(an: Boolean) {
        File(ordner, "sperre").writeText(if (an) "an" else "aus")
        if (an) leereBilder()
    }

    /** `jahre`, `album:<id>`, `geteilt:<id>` oder `person:<id>`. */
    fun quelle(id: Int): String = try {
        JSONObject(File(ordner, "quelle_$id.json").readText()).optString("quelle", "jahre")
    } catch (_: Exception) {
        "jahre"
    }

    fun name(quelle: String): String = try {
        ordner.listFiles()?.firstNotNullOfOrNull { f ->
            if (!f.name.startsWith("quelle_")) return@firstNotNullOfOrNull null
            val j = JSONObject(f.readText())
            j.optString("name").takeIf { j.optString("quelle") == quelle && it.isNotEmpty() }
        } ?: "Photo Vault"
    } catch (_: Exception) {
        "Photo Vault"
    }

    /** Was bei der Wahl der Quelle weggelassen wurde, weil es heikel wirkte (#727). */
    fun ohne(id: Int): Set<String> = try {
        val a = JSONObject(File(ordner, "quelle_$id.json").readText()).optJSONArray("ohne")
        if (a == null) emptySet() else (0 until a.length()).map { a.getString(it) }.toSet()
    } catch (_: Exception) {
        emptySet()
    }

    fun setzeQuelle(id: Int, quelle: String, name: String, ohne: Collection<String> = emptyList()) {
        val j = JSONObject().put("quelle", quelle).put("name", name)
        if (ohne.isNotEmpty()) j.put("ohne", JSONArray(ohne))
        File(ordner, "quelle_$id.json").writeText(j.toString())
        File(ordner, "bild_$id.jpg").delete()
        File(ordner, "text_$id.json").delete()
    }

    fun merke(id: Int, e: Fotowidget.Eintrag) {
        val bild = e.bild ?: return
        File(ordner, "bild_$id.jpg").outputStream().use { bild.compress(Bitmap.CompressFormat.JPEG, 85, it) }
        File(ordner, "text_$id.json").writeText(
            JSONObject()
                .put("titel", e.titel)
                .put("unterzeile", e.unterzeile)
                .put("aufnahme", e.aufnahme)
                .put("geteilt", e.geteilt)
                .toString(),
        )
    }

    fun letztes(id: Int): Fotowidget.Eintrag? = try {
        val bild = BitmapFactory.decodeFile(File(ordner, "bild_$id.jpg").path)
        val j = JSONObject(File(ordner, "text_$id.json").readText())
        bild?.let {
            Fotowidget.Eintrag(
                titel = j.optString("titel"),
                unterzeile = j.optString("unterzeile").takeIf { s -> s.isNotEmpty() },
                bild = it,
                aufnahme = j.optString("aufnahme").takeIf { s -> s.isNotEmpty() },
                geteilt = j.optString("geteilt").takeIf { s -> s.isNotEmpty() },
            )
        }
    } catch (_: Exception) {
        null
    }

    fun leereBilder() {
        ordner.listFiles()?.filter { it.name.startsWith("bild_") || it.name.startsWith("text_") }
            ?.forEach { it.delete() }
    }

    fun vergiss(id: Int) {
        listOf("quelle_$id.json", "bild_$id.jpg", "text_$id.json").forEach { File(ordner, it).delete() }
    }
}
