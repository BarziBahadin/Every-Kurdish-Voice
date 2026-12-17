package org.everykurdishvoice.app.calling

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.provider.ContactsContract.CommonDataKinds.Nickname
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.provider.ContactsContract.Data
import android.provider.ContactsContract.PhoneLookup
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.calling.PhoneNumber
import java.io.IOException

/** Every contact with a phone number, read on the phone only. null without permission. */
class Contacts(private val context: Context) {
    suspend fun load(): List<Person>? = withContext(Dispatchers.IO) {
        if (context.checkSelfPermission(Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) return@withContext null
        val phones = linkedMapOf<Long, Pair<String, String>>() // contact id → (name, first number)
        context.contentResolver.query(
            Phone.CONTENT_URI, arrayOf(Phone.CONTACT_ID, Phone.DISPLAY_NAME, Phone.NUMBER), null, null, null,
        )?.use { c ->
            while (c.moveToNext()) {
                val id = c.getLong(0)
                val name = c.getString(1).orEmpty()
                val number = c.getString(2).orEmpty()
                if (number.isNotBlank() && id !in phones) phones[id] = name to number
            }
        }
        val people = phones.values.filter { it.first.isNotBlank() }.map { (name, number) -> Person(name, number) }.toMutableList()
        // A nickname such as «دایکە» is how setup helpers often label family members.
        context.contentResolver.query(
            Data.CONTENT_URI, arrayOf(Data.CONTACT_ID, Nickname.NAME), "${Data.MIMETYPE} = ?", arrayOf(Nickname.CONTENT_ITEM_TYPE), null,
        )?.use { c ->
            while (c.moveToNext()) {
                val nickname = c.getString(1).orEmpty()
                val number = phones[c.getLong(0)]?.second
                if (nickname.isNotBlank() && number != null) people += Person(nickname, number)
            }
        }
        people
    }

    /** The photo saved with this number in the phone's contacts. */
    suspend fun photo(phone: String): Bitmap? = withContext(Dispatchers.IO) {
        if (context.checkSelfPermission(Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) return@withContext null
        val lookup = Uri.withAppendedPath(PhoneLookup.CONTENT_FILTER_URI, Uri.encode(PhoneNumber.dialable(phone)))
        try {
            val photo = context.contentResolver.query(lookup, arrayOf(PhoneLookup.PHOTO_URI), null, null, null)
                ?.use { c -> if (c.moveToFirst()) c.getString(0) else null } ?: return@withContext null
            context.contentResolver.openInputStream(Uri.parse(photo))?.use(BitmapFactory::decodeStream)
        } catch (e: IOException) {
            null
        }
    }
}
