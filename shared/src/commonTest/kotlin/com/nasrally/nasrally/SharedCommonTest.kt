package com.nasrally.nasrally

import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class SharedCommonTest {

    @Test
    fun testGenerateIcsContent() {
        val event = RallyCalendarEvent(
            id = "test-123",
            title = "Test Rally Event",
            description = "Fun driving rally",
            startDateIso = "2025-07-20",
            endDateIso = "2025-07-22"
        )
        val ics = generateIcsContent(event)
        assertTrue(ics.contains("BEGIN:VCALENDAR"))
        assertTrue(ics.contains("SUMMARY:Test Rally Event"))
        assertTrue(ics.contains("DESCRIPTION:Fun driving rally"))
        assertTrue(ics.contains("END:VCALENDAR"))
    }

    @Test
    fun testNotificationRateLimiter() {
        val groupId = "group-abc"
        val allowedFirst = NotificationManager.shouldAllowOutOfAppNotification(groupId, cooldownMillis = 5000L)
        assertTrue(allowedFirst)

        val allowedSecond = NotificationManager.shouldAllowOutOfAppNotification(groupId, cooldownMillis = 5000L)
        assertFalse(allowedSecond)
    }

    @Test
    fun testProfanityFilterDetectsObjectionableContentAndObfuscation() {
        assertFalse(ProfanityFilter.containsObjectionableContent("See you at the rally start line!"))
        assertFalse(ProfanityFilter.containsObjectionableContent("Driving a 2024 Porsche 911 GT3"))
        assertTrue(ProfanityFilter.containsObjectionableContent("You are a fucking idiot"))
        assertTrue(ProfanityFilter.containsObjectionableContent("What a b1tch"))
        assertTrue(ProfanityFilter.containsObjectionableContent("kys loser"))
    }

    @Test
    fun testInAppNotificationsTrackUnreadAndRespectActiveChat() {
        val groupA = "group-unread-a"
        val groupB = "group-unread-b"
        NotificationManager.resetGroupMessageCount(groupA)
        NotificationManager.resetGroupMessageCount(groupB)
        ActiveChatTracker.setActiveGroup(groupA)

        // Suppressed for active group
        NotificationManager.onInAppMessageReceived(groupA, "Rally A", "Alex", "Hey")
        assertEquals(null, NotificationManager.unreadCounts.value[groupA])

        // Incremented and banner triggered at threshold=1 for inactive group
        NotificationManager.onInAppMessageReceived(groupB, "Rally B", "Sam", "Meeting at 8")
        assertEquals(1, NotificationManager.unreadCounts.value[groupB])
        assertNotNull(NotificationManager.inAppBannerState.value)
        assertEquals("Rally B", NotificationManager.inAppBannerState.value?.groupName)

        // Reset clears both count and matching banner
        NotificationManager.resetGroupMessageCount(groupB)
        assertNull(NotificationManager.unreadCounts.value[groupB])
        assertNull(NotificationManager.inAppBannerState.value)
        ActiveChatTracker.setActiveGroup(null)
    }

    @Test
    fun testPersonInfoAndWaiverAuditSerialization() {
        val json = Json { ignoreUnknownKeys = true }
        val row = json.decodeFromString<SupabasePersonRow>(
            """{"id":"u1","name":"Jane Doe","privilege_level":"Admin","ai_summaries_enabled":false}"""
        )
        val person = row.toPersonInfo()
        assertEquals("Admin", person.privligeLevel)
        assertFalse(person.aiSummariesEnabled)

        val waiverInsert = SignedWaiverInsertRow(
            userId = "u1",
            waiverId = "w1",
            signedName = "Jane Doe",
            signedAt = "2026-12-24T00:00:00Z"
        )
        val encoded = json.encodeToString(waiverInsert)
        assertTrue(encoded.contains("signed_name"))
        assertTrue(encoded.contains("signed_at"))

        val reportInsert = ReportInsertRow(
            reporterId = "u1",
            reportedUserId = "u2",
            reason = ReportReason.HARASSMENT.label
        )
        assertTrue(json.encodeToString(reportInsert).contains("reported_user_id"))
    }
}
