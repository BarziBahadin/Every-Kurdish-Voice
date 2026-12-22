package org.everykurdishvoice.core.answers

import java.time.LocalDate
import java.time.ZonedDateTime
import java.time.chrono.HijrahDate
import java.time.temporal.ChronoField
import kotlin.math.abs
import kotlin.math.acos
import kotlin.math.asin
import kotlin.math.atan
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.sin
import kotlin.math.tan

data class Place(val latitude: Double, val longitude: Double)

/** Kurdish solar date: the Persian calendar's months, year + 1321 (Nowruz 2026 begins 2726). */
data class KurdishDate(val day: Int, val month: Int, val year: Int) {
    companion object {
        /** Gregorian → Persian (Jalali) with the published jalaali algorithm (no Android ICU needed). */
        fun of(date: LocalDate): KurdishDate {
            val jdn = date.toEpochDay() + 2_440_588
            var jy = date.year - 621
            val (leap, march) = jalCal(jy)
            val farvardin1 = LocalDate.of(date.year, 3, march).toEpochDay() + 2_440_588
            var k = (jdn - farvardin1).toInt()
            if (k >= 0) {
                if (k <= 185) return KurdishDate(k % 31 + 1, 1 + k / 31, jy + 1321)
                k -= 186
            } else {
                jy -= 1
                k += 179
                if (leap == 1) k += 1
            }
            return KurdishDate(k % 30 + 1, 7 + k / 30, jy + 1321)
        }

        /** Kurdish solar date → Gregorian; null when there is no such day («٣١ی ڕەشەمە»). */
        fun date(day: Int, month: Int, year: Int): LocalDate? {
            if (month !in 1..12 || day !in 1..31) return null
            val jy = year - 1321
            val start = LocalDate.of(jy + 621, 3, jalCal(jy).second)
            val date = start.plusDays((if (month <= 6) (month - 1) * 31 else 186 + (month - 7) * 30) + day - 1L)
            return date.takeIf { of(it) == KurdishDate(day, month, year) }
        }

        private val breaks = intArrayOf(
            -61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181, 1210, 1635, 2060, 2097, 2192, 2262, 2324, 2394, 2456, 3178,
        )

        /** (years since last leap, day in March of Farvardin 1). */
        private fun jalCal(jy: Int): Pair<Int, Int> {
            val gy = jy + 621
            var leapJ = -14
            var jp = breaks[0]
            var jump = 0
            for (i in 1 until breaks.size) {
                val jm = breaks[i]
                jump = jm - jp
                if (jy < jm) break
                leapJ += jump / 33 * 8 + jump % 33 / 4
                jp = jm
            }
            var n = jy - jp
            leapJ += n / 33 * 8 + (n % 33 + 3) / 4
            if (jump % 33 == 4 && jump - n == 4) leapJ += 1
            val leapG = gy / 4 - (gy / 100 + 1) * 3 / 4 - 150
            val march = 20 + leapJ - leapG
            if (jump - n < 6) n = n - jump + (jump + 4) / 33 * 33
            var leap = ((n + 1) % 33 - 1) % 4
            if (leap == -1) leap = 4
            return leap to march
        }
    }
}

/** Umm al-Qura Hijri date, from java.time (same tables as iOS `.islamicUmmAlQura`). */
internal fun hijri(date: LocalDate): Triple<Int, Int, Int> {
    val h = HijrahDate.from(date)
    return Triple(h.get(ChronoField.DAY_OF_MONTH), h.get(ChronoField.MONTH_OF_YEAR), h.get(ChronoField.YEAR))
}

/** Prayer times, Muslim World League (dawn 18°, night 17°), Shafi'i afternoon. After the public PrayTimes.org formulas. */
object PrayerTimes {
    val ERBIL = Place(36.19, 44.01)

    /** Hours after local midnight for dawn, noon, afternoon, sunset and night prayers. */
    fun hours(date: ZonedDateTime, place: Place): List<Double> {
        val timeZone = date.offset.totalSeconds / 3600.0
        val rad = Math.PI / 180
        val lat = place.latitude * rad
        var y = date.year.toDouble()
        var m = date.monthValue.toDouble()
        if (m <= 2) { y -= 1; m += 12 }
        val a = floor(y / 100)
        val julian = floor(365.25 * (y + 4716)) + floor(30.6001 * (m + 1)) + date.dayOfMonth + 2 - a + floor(a / 4) - 1524.5 -
            place.longitude / (15 * 24)

        fun sun(dayFraction: Double): Pair<Double, Double> {
            val d = julian + dayFraction - 2451545
            val g = (357.529 + 0.98560028 * d) * rad
            val q = 280.459 + 0.98564736 * d
            val l = (q + 1.915 * sin(g) + 0.020 * sin(2 * g)) * rad
            val e = (23.439 - 0.00000036 * d) * rad
            val ra = atan2(cos(e) * sin(l), cos(l)) / rad / 15
            var equation = q / 15 - ra
            equation -= 24 * floor(equation / 24)
            if (equation > 12) equation -= 24
            return asin(sin(e) * sin(l)) to equation
        }
        fun noon(hour: Double) = 12 - sun(hour / 24).second
        fun angleTime(angle: Double, hour: Double, before: Boolean): Double {
            val decl = sun(hour / 24).first
            val t = acos((-sin(angle * rad) - sin(decl) * sin(lat)) / (cos(decl) * cos(lat))) / rad / 15
            return noon(hour) + if (before) -t else t
        }
        val asrDecl = sun(13.0 / 24).first
        val asrAngle = -atan(1 / (1 + tan(abs(lat - asrDecl)))) / rad
        val local = listOf(
            angleTime(18.0, 5.0, true), noon(12.0), angleTime(asrAngle, 13.0, false),
            angleTime(0.833, 18.0, false), angleTime(17.0, 18.0, false),
        )
        return local.map { it + timeZone - place.longitude / 15 }
    }
}
