package com.nasrally.nasrally

import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class SharedLogicWebTest {

    @Test
    fun testWebPlatformAndLegalLinks() {
        val platform = getPlatform()
        assertTrue(platform.name.isNotBlank())
        assertFalse(platform.isDebugBuild)
        assertTrue(LegalLinks.TERMS_OF_SERVICE_URL.startsWith("https://"))
    }
}
