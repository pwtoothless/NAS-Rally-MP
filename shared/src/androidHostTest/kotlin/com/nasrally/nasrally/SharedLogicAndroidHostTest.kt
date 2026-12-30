package com.nasrally.nasrally

import kotlin.test.Test
import kotlin.test.assertTrue

class SharedLogicAndroidHostTest {

    @Test
    fun testAndroidPlatform() {
        val platform = getPlatform()
        assertTrue(platform.name.startsWith("Android"))
    }
}
