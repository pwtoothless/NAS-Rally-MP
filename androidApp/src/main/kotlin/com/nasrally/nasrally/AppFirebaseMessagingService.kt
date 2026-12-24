package com.nasrally.nasrally

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager as AndroidNotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/**
 * Firebase Cloud Messaging service handling push notification token refreshes and incoming message payloads.
 */
class AppFirebaseMessagingService : FirebaseMessagingService() {

    override fun onNewToken(token: String) {
        super.onNewToken(token)
        PushNotificationManager.registerToken(token, "android")
    }

    override fun onMessageReceived(message: RemoteMessage) {
        super.onMessageReceived(message)

        val groupId = message.data["group_id"] ?: ""
        val groupName = message.data["group_name"] ?: message.data["title"] ?: message.notification?.title ?: "New Message"
        val senderName = message.data["sender_name"] ?: "Someone"
        val bodyText = message.data["body"] ?: message.data["content"] ?: message.notification?.body ?: ""

        val currentActiveGroup = ActiveChatTracker.currentGroupId.value
        if (groupId.isNotBlank() && groupId == currentActiveGroup && NotificationManager.isAppInForeground) {
            return
        }

        if (NotificationManager.isAppInForeground) {
            NotificationManager.onInAppMessageReceived(
                groupId = groupId,
                groupName = groupName,
                senderName = senderName,
                text = bodyText
            )
            return
        }

        if (groupId.isNotBlank() && !NotificationManager.shouldAllowOutOfAppNotification(groupId)) {
            return
        }

        showSystemNotification(groupId, groupName, bodyText.ifBlank { "$senderName sent a message" })
    }

    private fun showSystemNotification(groupId: String, title: String, body: String) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                NASRallyApplication.CHANNEL_ID_MESSAGES,
                "Rally Chat & Announcements",
                AndroidNotificationManager.IMPORTANCE_HIGH
            )
            getSystemService(AndroidNotificationManager::class.java)?.createNotificationChannel(channel)
        }

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            if (groupId.isNotBlank()) {
                putExtra("group_id", groupId)
            }
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            groupId.hashCode(),
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, NASRallyApplication.CHANNEL_ID_MESSAGES)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        NotificationManagerCompat.from(this).notify(
            if (groupId.isNotBlank()) groupId.hashCode() else System.currentTimeMillis().toInt(),
            notification
        )
    }
}
