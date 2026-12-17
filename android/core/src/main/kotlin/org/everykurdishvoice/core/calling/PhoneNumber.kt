package org.everykurdishvoice.core.calling

object PhoneNumber {
    /** Only + and digits, as western digits: «٠٧٥٠ ١١١» → "0750111". */
    fun dialable(phone: String): String =
        phone.filter { it == '+' || it.isDigit() }.map { if (it == '+') '+' else '0' + it.digitToInt() }.joinToString("")

    /**
     * With the country code and no +, as WhatsApp links want it.
     * shortcut: a number starting with one 0 is taken as Iraqi (+964); other countries need + or 00 in Contacts.
     */
    fun international(digits: String): String = when {
        digits.startsWith("+") -> digits.drop(1)
        digits.startsWith("00") -> digits.drop(2)
        digits.startsWith("0") -> "964" + digits.drop(1)
        else -> digits
    }
}
