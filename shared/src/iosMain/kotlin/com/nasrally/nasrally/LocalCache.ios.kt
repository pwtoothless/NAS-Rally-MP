package com.nasrally.nasrally

import platform.Foundation.NSBundle
import platform.Foundation.NSUserDefaults

/**
 * iOS actual preference cache implementation backed by [NSUserDefaults.standardUserDefaults].
 */
actual object LocalCache {
    private val defaults = NSUserDefaults.standardUserDefaults

    actual fun getString(key: String): String? {
        return defaults.stringForKey(key)
    }

    actual fun setString(key: String, value: String) {
        defaults.setObject(value, forKey = key)
    }

    actual fun getLong(key: String): Long? {
        if (defaults.objectForKey(key) == null) return null
        return defaults.integerForKey(key)
    }

    actual fun setLong(key: String, value: Long) {
        defaults.setInteger(value, forKey = key)
    }

    actual fun remove(key: String) {
        defaults.removeObjectForKey(key)
    }

    actual fun clearAll() {
        val bundleId = NSBundle.mainBundle.bundleIdentifier
        if (bundleId != null) {
            defaults.removePersistentDomainForName(bundleId)
        }
    }
}
