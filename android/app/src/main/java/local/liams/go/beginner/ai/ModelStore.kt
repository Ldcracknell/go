package local.liams.go.beginner.ai

import android.content.Context
import java.io.File
import java.io.IOException

/**
 * Unpacks the bundled networks to real files, because KataGo can only load models from a path.
 * They live in the no-backup directory since they can always be recreated from the APK.
 */
class ModelStore(context: Context) {
    private val assets = context.applicationContext.assets
    private val directory = File(context.applicationContext.noBackupFilesDir, "models")

    fun file(name: String): File = File(directory, name)

    /** Makes sure [name] is unpacked and complete, and returns its file. */
    fun unpack(name: String): File {
        val target = file(name)
        val asset = "$name.model"
        val size = assets.openFd(asset).use { it.length }
        if (target.length() == size) return target

        directory.mkdirs()
        val partial = File(directory, "$name.partial")
        try {
            assets.open(asset).use { input -> partial.outputStream().use { input.copyTo(it) } }
            if (!partial.renameTo(target)) throw IOException("Could not save $name.")
        } finally {
            partial.delete()
        }
        return target
    }
}
