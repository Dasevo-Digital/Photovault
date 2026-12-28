package de.dasevo.photovault

import android.content.Context
import android.content.res.Configuration
import android.os.LocaleList
import java.util.Locale

/**
 * Die Sprache ausserhalb der App (#733): im Widget und in seiner Wahl der
 * Quelle. Dieselbe Regel wie in der App (lib/sprache.dart): die Wahl aus
 * den Einstellungen der App, sonst die erste Sprache des Telefons, die die
 * App kann, sonst Englisch.
 *
 * Die Wahl legt die App über `Gemeinsam.setzeSprache` in den
 * [Fotowidgetstand]. Name und Beschreibung des Widgets in der Auswahl des
 * Launchers wählt das System selbst aus den Ressourcen.
 */
object Sprachwahl {
    private val bekannt = setOf("de", "en")

    fun regel(gewaehlt: String?, telefon: List<String>): String {
        if (gewaehlt != null && gewaehlt in bekannt) return gewaehlt
        return telefon.firstOrNull { it in bekannt } ?: "en"
    }

    fun locale(context: Context): Locale {
        val telefon = context.resources.configuration.locales
        val code = regel(
            Fotowidgetstand(context).sprache,
            (0 until telefon.size()).map { telefon[it].language },
        )
        return Locale.forLanguageTag(code)
    }

    /** [context] mit Ressourcen in dieser Sprache. */
    fun kontext(context: Context): Context {
        val k = Configuration(context.resources.configuration)
        k.setLocales(LocaleList(locale(context)))
        return context.createConfigurationContext(k)
    }
}
