package com.nasrally.nasrally

/**
 * Shared legal and support URLs matching published static web routes, Supabase Storage `legal` bucket, and store listings.
 */
object LegalLinks {
    const val PRIVACY_POLICY_URL = "https://web-nas-rally.mayflower-paradise.us/privacy"
    const val TERMS_OF_SERVICE_URL = "https://web-nas-rally.mayflower-paradise.us/terms"
    const val ACCOUNT_DELETION_URL = "https://web-nas-rally.mayflower-paradise.us/delete-account"
    const val SUPPORT_EMAIL = "info@nasrally.com"

    /** Public read-only Supabase Storage bucket hosting `privacy-policy.md` and `terms_of_service.md`. */
    const val LEGAL_BUCKET_NAME = "legal"
    const val PRIVACY_POLICY_MD_URL =
        "https://api-nas-rally.mayflower-paradise.us/storage/v1/object/public/$LEGAL_BUCKET_NAME/privacy-policy.md"
    const val TERMS_OF_SERVICE_MD_URL =
        "https://api-nas-rally.mayflower-paradise.us/storage/v1/object/public/$LEGAL_BUCKET_NAME/terms_of_service.md"
}
