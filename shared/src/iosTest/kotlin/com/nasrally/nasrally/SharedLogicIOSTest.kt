package com.nasrally.nasrally

import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class SharedLogicIOSTest {

    @Test
    fun testIOSPlatformAndLegalLinks() {
        val platform = getPlatform()
        assertTrue(platform.name.isNotBlank())
        assertFalse(platform.isDebugBuild)
        assertTrue(LegalLinks.ACCOUNT_DELETION_URL.startsWith("https://"))
    }
}
