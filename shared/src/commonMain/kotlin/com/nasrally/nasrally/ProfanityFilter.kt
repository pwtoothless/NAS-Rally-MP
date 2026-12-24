package com.nasrally.nasrally

/**
 * Client-side objectionable content and profanity filter (Apple Guideline 1.2 & Play UGC Policy).
 * Works alongside Postgres triggers to block abusive or profane text immediately in the UI.
 */
object ProfanityFilter {
    private val blockedTerms = listOf(
        "fuck", "fucking", "fucker", "shit", "shitty", "bitch", "cunt",
        "nigger", "nigga", "faggot", "fag", "kike", "spic", "chink",
        "wetback", "retard", "retarded", "whore", "slut", "kys"
    )

    private val blockedPhrases = listOf(
        "kill yourself"
    )

    private fun normalize(text: String): String {
        val sb = StringBuilder(text.length)
        for (ch in text.lowercase()) {
            val mapped = when (ch) {
                '0' -> 'o'
                '1', '!' -> 'i'
                '3' -> 'e'
                '4', '@' -> 'a'
                '5', '$' -> 's'
                '7' -> 't'
                else -> ch
            }
            sb.append(mapped)
        }
        return sb.toString()
    }

    /**
     * Returns `true` if [text] contains objectionable terms or slurs.
     */
    fun containsObjectionableContent(text: String): Boolean {
        if (text.isBlank()) return false
        val normalized = normalize(text)
        if (blockedPhrases.any { normalized.contains(it) }) return true

        val words = normalized
            .split(Regex("[^a-z]+"))
            .filter { it.isNotEmpty() }

        return words.any { it in blockedTerms }
    }
}
