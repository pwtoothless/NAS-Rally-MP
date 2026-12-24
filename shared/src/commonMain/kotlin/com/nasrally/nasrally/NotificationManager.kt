package com.nasrally.nasrally

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlin.time.Clock

/**
 * Data payload for in-app floating banner notifications.
 *
 * @property groupId Target group chat ID.
 * @property groupName Display name of the group.
 * @property unreadCount Accumulated unread message count.
 * @property latestSenderName Display name of the last message sender.
 * @property latestMessageText Content preview of the last message.
 */
data class InAppBannerData(
    val groupId: String,
    val groupName: String,
    val unreadCount: Int,
    val latestSenderName: String,
    val latestMessageText: String
)

/**
 * Singleton managing in-app chat banner notifications, unread message counts,
 * rate-limiting out-of-app system alerts, and foreground state tracking.
 */
object NotificationManager {
    private const val DEFAULT_COOLDOWN_MILLIS = 20_000L // 20 seconds rate limit
    private const val IN_APP_BANNER_THRESHOLD = 1
    private const val IN_APP_BANNER_COOLDOWN_MILLIS = 3_000L

    private val lastNotificationTimestamp = MutableStateFlow<Map<String, Long>>(emptyMap())
    private val lastBannerTimestamp = MutableStateFlow<Map<String, Long>>(emptyMap())
    private val _unreadCounts = MutableStateFlow<Map<String, Int>>(emptyMap())

    /**
     * [StateFlow] mapping group IDs to unread message counts accumulated while in-app.
     */
    val unreadCounts: StateFlow<Map<String, Int>> = _unreadCounts.asStateFlow()

    /**
     * Whether the application is currently actively in the foreground.
     */
    var isAppInForeground: Boolean = true

    private val _inAppBannerState = MutableStateFlow<InAppBannerData?>(null)

    /**
     * [StateFlow] emitting current active in-app banner data, or `null` if hidden.
     */
    val inAppBannerState: StateFlow<InAppBannerData?> = _inAppBannerState.asStateFlow()

    /**
     * Retrieves the current banner data payload.
     */
    @Suppress("UNUSED")
    val currentBannerData: InAppBannerData? get() = _inAppBannerState.value

    private var onBannerDataChangedListener: ((InAppBannerData?) -> Unit)? = null

    /**
     * Registers a listener callback invoked when banner state changes.
     */
    @Suppress("UNUSED")
    fun setOnBannerDataChangedListener(listener: ((InAppBannerData?) -> Unit)?) {
        onBannerDataChangedListener = listener
        listener?.invoke(_inAppBannerState.value)
    }

    /**
     * Determines whether an out-of-app notification should be displayed
     * based on the rate-limiting rules (e.g. max 1 notification per group every 20 seconds).
     *
     * @param groupId Target group ID.
     * @param cooldownMillis Minimum required time gap between notifications.
     * @return `true` if allowed; `false` if rate-limited.
     */
    fun shouldAllowOutOfAppNotification(groupId: String, cooldownMillis: Long = DEFAULT_COOLDOWN_MILLIS): Boolean {
        val now = Clock.System.now().toEpochMilliseconds()
        var allowed = false
        lastNotificationTimestamp.update { current ->
            val lastTime = current[groupId] ?: 0L
            val globalLastTime = current["_global_"] ?: 0L

            if (now - lastTime >= cooldownMillis && now - globalLastTime >= (cooldownMillis / 2)) {
                allowed = true
                current + (groupId to now) + ("_global_" to now)
            } else {
                allowed = false
                current
            }
        }
        return allowed
    }

    /**
     * Called when a message payload is received while the user is inside the app.
     * Increments unread count for [groupId] and triggers a subtle coalesced banner overlay.
     *
     * @param groupId Group chat ID.
     * @param groupName Group chat display name.
     * @param senderName Sender's name.
     * @param text Message body text.
     */
    fun onInAppMessageReceived(
        groupId: String,
        groupName: String,
        senderName: String = "Someone",
        text: String = ""
    ) {
        val currentActiveGroup = ActiveChatTracker.currentGroupId.value
        if (groupId.isNotBlank() && groupId == currentActiveGroup) {
            return
        }

        var updatedCount = 0
        _unreadCounts.update { current ->
            val newCount = (current[groupId] ?: 0) + 1
            updatedCount = newCount
            current + (groupId to newCount)
        }

        val now = Clock.System.now().toEpochMilliseconds()
        var shouldTriggerBanner = false
        lastBannerTimestamp.update { current ->
            val last = current[groupId] ?: 0L
            if (updatedCount >= IN_APP_BANNER_THRESHOLD && (now - last >= IN_APP_BANNER_COOLDOWN_MILLIS || _inAppBannerState.value?.groupId == groupId)) {
                shouldTriggerBanner = true
                current + (groupId to now)
            } else {
                current
            }
        }

        if (shouldTriggerBanner) {
            val banner = InAppBannerData(
                groupId = groupId,
                groupName = groupName.ifBlank { "Group Chat" },
                unreadCount = updatedCount,
                latestSenderName = senderName.ifBlank { "Someone" },
                latestMessageText = text
            )
            _inAppBannerState.value = banner
            onBannerDataChangedListener?.invoke(banner)
        }
    }

    /**
     * Dismisses the active in-app banner overlay.
     */
    fun dismissInAppBanner() {
        _inAppBannerState.value = null
        onBannerDataChangedListener?.invoke(null)
    }

    /**
     * Resets accumulated unread message count for [groupId] and dismisses matching banners.
     */
    fun resetGroupMessageCount(groupId: String) {
        _unreadCounts.update { current ->
            current - groupId
        }
        if (_inAppBannerState.value?.groupId == groupId) {
            dismissInAppBanner()
        }
    }
}
