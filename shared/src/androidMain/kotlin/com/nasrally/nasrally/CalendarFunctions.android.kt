package com.nasrally.nasrally

import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.CalendarContract
import android.widget.Toast
import java.time.Instant
import java.time.OffsetDateTime

/**
 * Android actual calendar manager implementation.
 *
 * Launches an [Intent.ACTION_INSERT] intent to add events to the native Android System Calendar via [CalendarContract],
 * populating start and end timestamps and handling missing calendar apps gracefully.
 */
actual object CalendarManager {
    actual fun addEventToCalendar(event: RallyCalendarEvent) {
        val ctx = AndroidContextHolder.get() ?: return
        try {
            val intent = Intent(Intent.ACTION_INSERT).apply {
                data = CalendarContract.Events.CONTENT_URI
                putExtra(CalendarContract.Events.TITLE, event.title)
                putExtra(CalendarContract.Events.DESCRIPTION, event.description ?: "NAS Rally Event: ${event.title}")
                parseIsoMillis(event.startDateIso)?.let { startMs ->
                    putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, startMs)
                }
                parseIsoMillis(event.endDateIso)?.let { endMs ->
                    putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMs)
                }
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (intent.resolveActivity(ctx.packageManager) != null) {
                ctx.startActivity(intent)
            } else {
                Handler(Looper.getMainLooper()).post {
                    Toast.makeText(ctx, "No calendar app found on this device.", Toast.LENGTH_SHORT).show()
                }
            }
        } catch (e: Exception) {
            println("Error adding event to Android calendar: ${e.message}")
            Handler(Looper.getMainLooper()).post {
                Toast.makeText(ctx, "Unable to open calendar app.", Toast.LENGTH_SHORT).show()
            }
        }
    }

    private fun parseIsoMillis(iso: String?): Long? {
        if (iso.isNullOrBlank()) return null
        return runCatching { Instant.parse(iso).toEpochMilli() }.getOrNull()
            ?: runCatching { OffsetDateTime.parse(iso).toInstant().toEpochMilli() }.getOrNull()
    }
}
