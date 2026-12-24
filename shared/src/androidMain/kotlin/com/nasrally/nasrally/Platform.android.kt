package com.nasrally.nasrally

import android.content.pm.ApplicationInfo
import android.os.Build

/**
 * Android platform descriptor implementation.
 */
class AndroidPlatform : Platform {
    override val name: String = "Android ${Build.VERSION.SDK_INT}"
    override val isDebugBuild: Boolean
        get() {
            val ctx = AndroidContextHolder.get() ?: return false
            return (ctx.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        }
}

/**
 * Returns [AndroidPlatform] instance.
 */
actual fun getPlatform(): Platform = AndroidPlatform()
