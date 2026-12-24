package com.nasrally.nasrally

import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class SharedLogicDesktopTest {

    @Test
    fun testJvmPlatformAndLegalLinks() {
        val platform = getPlatform()
        assertTrue(platform.name.startsWith("Java"))
        assertFalse(platform.isDebugBuild)
        assertTrue(LegalLinks.PRIVACY_POLICY_URL.startsWith("https://"))
    }
}
