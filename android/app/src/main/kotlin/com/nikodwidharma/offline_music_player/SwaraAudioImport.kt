package com.nikodwidharma.offline_music_player

import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

/** Copies audio shared from other apps into the public Music/Swara Imports
 * folder so the normal library scanner can index it. No new permission:
 * the share grant provides read access and MediaStore provides the write. */
object SwaraAudioImport {
    private enum class Outcome { COPIED, DUPLICATE, FAILED }
    private data class CopyResult(val outcome: Outcome, val path: String? = null)

    private const val BUFFER = 8192
    private val executor = Executors.newSingleThreadExecutor()
    private val extensions = Regex("(?i)\\.(mp3|flac|wav|m4a|ogg|opus|aac|wma)$")
    private val swaraDir =
        Environment.DIRECTORY_MUSIC + "/Swara Imports"

    fun import(context: Context, uris: List<Uri>, callback: (Map<String, Any>) -> Unit) {
        executor.execute {
            var imported = 0
            var skipped = 0
            var failed = 0
            val paths = ArrayList<String>()
            for (uri in uris) {
                try {
                    val name = displayName(context, uri)
                    if (name == null || !extensions.containsMatchIn(name)) {
                        failed++
                        continue
                    }
                    val result = copy(context, uri, name)
                    when (result.outcome) {
                        Outcome.COPIED -> {
                            imported++
                            result.path?.let { paths.add(it) }
                        }
                        Outcome.DUPLICATE -> skipped++
                        else -> failed++
                    }
                } catch (_: Exception) {
                    failed++
                }
            }
            android.os.Handler(android.os.Looper.getMainLooper()).post {
                callback(
                    mapOf(
                        "imported" to imported,
                        "skipped" to skipped,
                        "failed" to failed,
                        "paths" to paths,
                    )
                )
            }
        }
    }

    private fun displayName(context: Context, uri: Uri): String? {
        val projection = arrayOf(OpenableColumns.DISPLAY_NAME)
        val cursor = context.contentResolver.query(uri, projection, null, null, null)
        val raw = cursor?.use { c ->
            if (c.moveToFirst()) {
                val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) c.getString(idx) else null
            } else null
        } ?: uri.lastPathSegment
        if (raw.isNullOrEmpty()) return null
        return raw.replace("/", "_").replace("\\", "_").trim()
    }

    private fun copy(context: Context, uri: Uri, name: String): CopyResult {
        if (Build.VERSION.SDK_INT >= 29) {
            val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
            // Never delete a pre-existing MediaStore row. A row left pending
            // by an interrupted copy backs a real file, so deleting it would
            // remove that file from the device. Reuse the pending row instead.
            val projection = arrayOf(
                MediaStore.MediaColumns._ID,
                MediaStore.MediaColumns.IS_PENDING,
            )
            val selection = "${MediaStore.MediaColumns.DISPLAY_NAME}=? AND " +
                "${MediaStore.MediaColumns.RELATIVE_PATH} IN (?, ?)"
            val existing = context.contentResolver.query(
                collection,
                projection,
                selection,
                // MediaProvider stores RELATIVE_PATH with a trailing slash,
                // so matching only the bare form never found a previous
                // import: duplicates were inserted and pending rows orphaned.
                arrayOf(name, swaraDir, "$swaraDir/"),
                null,
            )
            var committed = false
            var pendingUri: Uri? = null
            existing?.use { cursor ->
                while (cursor.moveToNext()) {
                    val pending = cursor.getInt(
                        cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.IS_PENDING))
                    if (pending == 0) {
                        committed = true
                        break
                    }
                    if (pendingUri == null) {
                        val id = cursor.getLong(
                            cursor.getColumnIndexOrThrow(MediaStore.MediaColumns._ID))
                        pendingUri = android.content.ContentUris.withAppendedId(collection, id)
                    }
                }
            }
            if (committed) return CopyResult(Outcome.DUPLICATE)
            // Only rows this call creates may be removed on a copy failure.
            val target: Uri = pendingUri ?: run {
                val values = android.content.ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                    put(MediaStore.MediaColumns.MIME_TYPE, mimeOf(name))
                    put(MediaStore.MediaColumns.RELATIVE_PATH, swaraDir)
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                context.contentResolver.insert(collection, values)
                    ?: return CopyResult(Outcome.FAILED)
            }
            try {
                context.contentResolver.openInputStream(uri)?.use { input ->
                    context.contentResolver.openOutputStream(target)?.use { output ->
                        val buffer = ByteArray(BUFFER)
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            output.write(buffer, 0, read)
                        }
                        output.flush()
                    }
                } ?: throw IllegalStateException("Could not open source")
                val done = android.content.ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                val updated = context.contentResolver.update(target, done, null, null)
                // A row that stays pending never appears in the library, so
                // reporting success would lie to the user.
                if (updated <= 0) return CopyResult(Outcome.FAILED)
                return CopyResult(Outcome.COPIED, target.toString())
            } catch (e: Exception) {
                // Leave the row pending. The next share of the same file
                // reuses it, so no file is ever removed without consent.
                throw e
            }
        }
        // API 26-28: WRITE_EXTERNAL_STORAGE is already declared.
        val dir = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC),
            "Swara Imports",
        )
        if (!dir.exists()) dir.mkdirs()
        val target = File(dir, name)
        if (target.exists()) return CopyResult(Outcome.DUPLICATE)
        // Copy to a part file first: a failure halfway must not leave a
        // truncated file that later looks like a finished duplicate.
        val partial = File(dir, "$name.part")
        try {
            context.contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(partial).use { output ->
                    val buffer = ByteArray(BUFFER)
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        output.write(buffer, 0, read)
                    }
                    output.flush()
                }
            } ?: throw IllegalStateException("Could not open source")
            if (!partial.renameTo(target)) {
                return CopyResult(Outcome.FAILED)
            }
        } catch (e: Exception) {
            partial.delete()
            throw e
        }
        MediaScannerConnection.scanFile(
            context, arrayOf(target.absolutePath), arrayOf(mimeOf(name)), null)
        return CopyResult(Outcome.COPIED, target.absolutePath)
    }

    private fun mimeOf(name: String): String = when {
        name.endsWith(".flac", true) -> "audio/flac"
        name.endsWith(".wav", true) -> "audio/wav"
        name.endsWith(".m4a", true) -> "audio/mp4"
        name.endsWith(".ogg", true) || name.endsWith(".opus", true) -> "audio/ogg"
        name.endsWith(".aac", true) -> "audio/aac"
        name.endsWith(".wma", true) -> "audio/x-ms-wma"
        else -> "audio/mpeg"
    }
}
