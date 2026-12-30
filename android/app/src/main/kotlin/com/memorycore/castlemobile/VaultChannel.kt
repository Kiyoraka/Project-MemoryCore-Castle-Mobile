package com.memorycore.castlemobile

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.GeneralSecurityException
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Locks and opens the member's own API keys. The lock itself lives in Android's Keystore and cannot leave this phone,
 * so a copy of the database opens nowhere else. Nothing here is ever logged.
 */
class VaultChannel(messenger: BinaryMessenger) {
    init {
        MethodChannel(messenger, "castle/vault").setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val name = call.argument<String>("name") ?: return result.error("name", "No name.", null)
        try {
            when (call.method) {
                "lock" -> result.success(lock(name, call.argument<String>("words")!!))
                "open" -> result.success(open(name, call.argument<String>("locked")!!))
                else -> result.notImplemented()
            }
        } catch (e: GeneralSecurityException) {
            // Only the kind of failure, never what was being locked.
            result.error("vault", e.javaClass.simpleName, null)
        } catch (e: IllegalArgumentException) {
            result.error("vault", e.javaClass.simpleName, null)
        }
    }

    private fun lock(name: String, words: String): String {
        val cipher = Cipher.getInstance(CIPHER)
        cipher.init(Cipher.ENCRYPT_MODE, key())
        // The name is sealed in too, so one key's box cannot be put in another's place.
        cipher.updateAAD(name.toByteArray())
        return Base64.encodeToString(cipher.iv + cipher.doFinal(words.toByteArray()), Base64.NO_WRAP)
    }

    private fun open(name: String, locked: String): String {
        val box = Base64.decode(locked, Base64.NO_WRAP)
        require(box.size > IV_BYTES)
        val cipher = Cipher.getInstance(CIPHER)
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(TAG_BITS, box, 0, IV_BYTES))
        cipher.updateAAD(name.toByteArray())
        return String(cipher.doFinal(box, IV_BYTES, box.size - IV_BYTES))
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance(STORE).apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val maker = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, STORE)
        maker.init(
            KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build(),
        )
        return maker.generateKey()
    }

    private companion object {
        const val STORE = "AndroidKeyStore"
        const val ALIAS = "castle_keys"
        const val CIPHER = "AES/GCM/NoPadding"
        const val IV_BYTES = 12
        const val TAG_BITS = 128
    }
}
