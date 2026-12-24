package com.nasrally.nasrally

import android.content.Context

/**
 * Holds the application [Context] initialized at startup in [NASRallyApplication],
 * avoiding hidden-API `ActivityThread` reflection on Android 15/16.
 */
object AndroidContextHolder {
    @Volatile
    private var appContext: Context? = null

    fun init(context: Context) {
        appContext = context.applicationContext
    }

    fun get(): Context? = appContext
}
