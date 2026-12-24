package com.nasrally.nasrally

import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class SharedLogicAndroidHostTest {

    @Test
    fun testAndroidPlatformAndTestUserFlag() {
        val platform = getPlatform()
        assertTrue(platform.name.startsWith("Android"))
        assertTrue(PersonInfo.testUser.isTestUser)
        assertFalse(PersonInfo(id = "user-1", name = "Real User").isTestUser)
    }
}
