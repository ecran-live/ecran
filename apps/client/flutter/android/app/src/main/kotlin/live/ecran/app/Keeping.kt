package live.ecran.app

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.security.KeyStore
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Where the server the television is paired with is kept between
 * launches: one file, sealed by a key that is made in Android's keystore
 * and never leaves it, in the folder no backup reads.
 *
 * What the bytes are is Dart's to say and to read back. Here they are
 * sealed and opened whole: what cannot be opened is nothing, and the
 * television then joins a server anew.
 */
class Keeping(context: Context) : MethodChannel.MethodCallHandler {
    private val file = File(context.noBackupFilesDir, "server")
    private val coming = File(context.noBackupFilesDir, "server.coming")
    private val main = Handler(Looper.getMainLooper())

    /** The keystore may take its time: it is asked off the thread that draws. */
    private val worker: ExecutorService = Executors.newSingleThreadExecutor()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "load" -> off(result) { load() }
            "save" -> when (val bytes = call.arguments) {
                null -> off(result) { forget() }
                is ByteArray -> off(result) { save(bytes) }
                else -> result.success(false)
            }
            else -> result.notImplemented()
        }
    }

    fun end() {
        worker.shutdown()
    }

    private fun off(result: MethodChannel.Result, what: () -> Any?) {
        try {
            worker.execute {
                val answer = what()
                main.post { result.success(answer) }
            }
        } catch (_: RuntimeException) {
            result.success(null)
        }
    }

    /** What was kept, opened; nothing where nothing was kept or it cannot be opened. */
    private fun load(): ByteArray? {
        try {
            if (!file.isFile || file.length() > MOST + NONCE + TAG) return null
            val sealed = file.readBytes()
            if (sealed.size <= NONCE + TAG) return null
            val key = key(make = false) ?: return null
            val cipher = Cipher.getInstance(SEAL)
            cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(TAG * 8, sealed, 0, NONCE))
            cipher.updateAAD(WHAT)
            return cipher.doFinal(sealed, NONCE, sealed.size - NONCE)
        } catch (_: Exception) {
            return null
        }
    }

    /**
     * Seals the bytes and puts them in the kept file's place in one
     * step: a television that lost its power in between has the older
     * file whole, or the newer.
     */
    private fun save(bytes: ByteArray): Boolean {
        try {
            if (bytes.size > MOST) return false
            val key = key(make = true) ?: return false
            val cipher = Cipher.getInstance(SEAL)
            // The keystore makes a new nonce for each sealing.
            cipher.init(Cipher.ENCRYPT_MODE, key)
            val nonce = cipher.iv
            if (nonce == null || nonce.size != NONCE) return false
            cipher.updateAAD(WHAT)
            val sealed = cipher.doFinal(bytes)
            FileOutputStream(coming).use {
                it.write(nonce)
                it.write(sealed)
                it.fd.sync()
            }
            if (coming.renameTo(file)) return true
            coming.delete()
            return false
        } catch (_: Exception) {
            coming.delete()
            return false
        }
    }

    /** The file goes, and the key with it: nothing is left that it opened. */
    private fun forget(): Boolean {
        try {
            coming.delete()
            file.delete()
            KeyStore.getInstance(KEYSTORE).apply { load(null) }.deleteEntry(ALIAS)
        } catch (_: Exception) {
            // What counts is whether the file is gone.
        }
        return !file.exists()
    }

    private fun key(make: Boolean): SecretKey? {
        val store = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        if (!make) return null
        val maker = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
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
        const val KEYSTORE = "AndroidKeyStore"
        const val ALIAS = "live.ecran.app.server"
        const val SEAL = "AES/GCM/NoPadding"
        const val NONCE = 12
        const val TAG = 16

        /** As much as Dart reads back of what was kept. */
        const val MOST = 16 shl 10

        /** Sealed with the bytes, so that they open as this and as nothing else. */
        val WHAT = Channels.KEEPING.toByteArray()
    }
}
