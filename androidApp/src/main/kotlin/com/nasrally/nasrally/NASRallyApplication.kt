package com.nasrally.nasrally

import android.app.Activity
import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager as AndroidNotificationManager
import android.os.Build
import android.os.Bundle

/**
 * Custom [Application] initializing [AndroidContextHolder], creating notification channels,
 * and tracking accurate foreground/background lifecycle state for push vs. in-app routing.
 */
class NASRallyApplication : Application(), Application.ActivityLifecycleCallbacks {

    private var startedActivities = 0

    override fun onCreate() {
        super.onCreate()
        AndroidContextHolder.init(this)
        NotificationManager.isAppInForeground = false
        registerActivityLifecycleCallbacks(this)
        createNotificationChannel()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID_MESSAGES,
                "Rally Chat & Announcements",
                AndroidNotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Real-time messages and rally updates from NAS Rally."
            }
            val systemManager = getSystemService(AndroidNotificationManager::class.java)
            systemManager?.createNotificationChannel(channel)
        }
    }

    override fun onActivityStarted(activity: Activity) {
        startedActivities++
        if (startedActivities > 0) {
            NotificationManager.isAppInForeground = true
        }
    }

    override fun onActivityStopped(activity: Activity) {
        if (!activity.isChangingConfigurations) {
            startedActivities = (startedActivities - 1).coerceAtLeast(0)
            if (startedActivities == 0) {
                NotificationManager.isAppInForeground = false
            }
        }
    }

    override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {}
    override fun onActivityResumed(activity: Activity) {}
    override fun onActivityPaused(activity: Activity) {}
    override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) {}
    override fun onActivityDestroyed(activity: Activity) {}

    companion object {
        const val CHANNEL_ID_MESSAGES = "nas_rally_messages"
    }
}
