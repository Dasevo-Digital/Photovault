package de.dasevo.photovault

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FragmentActivity: Die App-Sperre (local_auth, #376) braucht sie für den
// Dialog zum Fingerabdruck.
class MainActivity : FlutterFragmentActivity() {
    private var akkuAntwort: MethodChannel.Result? = null

    private val akkuFrei: Boolean
        get() =
            getSystemService(PowerManager::class.java)
                .isIgnoringBatteryOptimizations(packageName)

    private var benachrichtigungsAntwort: MethodChannel.Result? = null

    /** Ab Android 13 auch false, solange POST_NOTIFICATIONS fehlt. */
    private val benachrichtigungenAn: Boolean
        get() = NotificationManagerCompat.from(this).areNotificationsEnabled()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // „Nur im WLAN“ (#705, lib/sicherung/netz.dart): Der Hotspot eines
        // anderen Telefons hängt per WLAN an, Android kennt ihn aber als
        // getaktet. In der Engine von WorkManager fehlt der Kanal; dort hält
        // die Bedingung UNMETERED an.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "de.dasevo.photovault/netz")
            .setMethodCallHandler { aufruf, antwort ->
                if (aufruf.method == "teuer") {
                    antwort.success(
                        getSystemService(ConnectivityManager::class.java)?.isActiveNetworkMetered,
                    )
                } else {
                    antwort.notImplemented()
                }
            }
        // Neue Fotos gleich sichern (lib/sicherung/sofort.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "de.dasevo.photovault/gemeinsam")
            .setMethodCallHandler { aufruf, antwort ->
                when (aufruf.method) {
                    "sofort" -> {
                        val an = aufruf.argument<Boolean>("an") == true
                        Fotowaechter.stelle(
                            applicationContext,
                            an,
                            nurWlan = aufruf.argument<Boolean>("nurWlan") != false,
                            nurBeimLaden = aufruf.argument<Boolean>("nurBeimLaden") == true,
                        )
                        antwort.success(if (an) "an" else "aus")
                    }
                    // App-Sperre (#376): kein Bild im Umschalter, keine
                    // Bildschirmfotos, solange sie an ist.
                    "abdeckung" -> {
                        if (aufruf.arguments == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        antwort.success(null)
                    }
                    // Die Frist der App-Sperre (#382): Zeit seit dem Start des
                    // Geräts, auch im Tiefschlaf. Anders als die Uhrzeit lässt
                    // sie sich nicht zurückstellen.
                    "laufzeit" -> antwort.success(SystemClock.elapsedRealtime())
                    // Verbindung, App-Sperre (#701) und Sprache (#733) fürs Widget.
                    "setze", "loesche", "appSperre", "sprache" -> {
                        Fotowidget.gemeinsam(applicationContext, aufruf)
                        antwort.success(null)
                    }
                    "akkuFrei" -> antwort.success(akkuFrei)
                    "akkuFreigeben" -> {
                        // Ein zweiter Tipp, solange der Dialog aufgeht.
                        akkuAntwort?.success(akkuFrei)
                        akkuAntwort = antwort
                        try {
                            @Suppress("BatteryLife")
                            startActivityForResult(
                                Intent(
                                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                    Uri.parse("package:$packageName"),
                                ),
                                AKKU_ANFRAGE,
                            )
                        } catch (_: ActivityNotFoundException) {
                            // Nicht jeder Hersteller hat diesen Dialog.
                            akkuAntwort = null
                            antwort.success(akkuFrei)
                        }
                    }
                    else -> antwort.notImplemented()
                }
            }
        // Das Recht für Benachrichtigungen (#731, lib/benachrichtigungen.dart):
        // Ab Android 13 ein Laufzeitrecht, nach dem sonst niemand fragte.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "de.dasevo.photovault/benachrichtigungen")
            .setMethodCallHandler { aufruf, antwort ->
                when (aufruf.method) {
                    "erlaubt" -> antwort.success(benachrichtigungenAn)
                    "frage" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU || benachrichtigungenAn) {
                            antwort.success(benachrichtigungenAn)
                        } else {
                            // Ein zweiter Aufruf, solange der Dialog offen ist.
                            benachrichtigungsAntwort?.success(benachrichtigungenAn)
                            benachrichtigungsAntwort = antwort
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                BENACHRICHTIGUNG_ANFRAGE,
                            )
                        }
                    }
                    "einstellungen" -> {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
                            )
                        } catch (_: ActivityNotFoundException) {
                            startActivity(
                                Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:$packageName"),
                                ),
                            )
                        }
                        antwort.success(null)
                    }
                    else -> antwort.notImplemented()
                }
            }
        // Ein Tipp auf das Widget öffnet das Foto (lib/widgetziel.dart).
        Fotowidget.verbinde(flutterEngine)
        // Erinnerungen und Kamera der Fotorituale (#725).
        Rituale.verbinde(this, flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        // Die Plugins (photo_manager, geolocator) hören hinter super mit.
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == BENACHRICHTIGUNG_ANFRAGE) {
            benachrichtigungsAntwort?.success(benachrichtigungenAn)
            benachrichtigungsAntwort = null
        }
    }

    @Deprecated("Der Kanal braucht das Ergebnis des Systemdialogs.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == AKKU_ANFRAGE) {
            akkuAntwort?.success(akkuFrei)
            akkuAntwort = null
        }
    }

    private companion object {
        const val AKKU_ANFRAGE = 4711
        const val BENACHRICHTIGUNG_ANFRAGE = 4712
    }
}
