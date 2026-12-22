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
    private data class SourceInfo(val name: String, val size: Long?)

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
                    val info = sourceInfo(context, uri)
                    if (info == null || !extensions.containsMatchIn(info.name)) {
                        failed++
                        continue
                    }
                    val result = copy(context, uri, info.name, info.size)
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

    private fun sourceInfo(context: Context, uri: Uri): SourceInfo? {
        val projection = arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        var size: Long? = null
        val raw = try {
            context.contentResolver.query(uri, projection, null, null, null)?.use { c ->
                if (!c.moveToFirst()) {
                    null
                } else {
                    val nameIdx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    val sizeIdx = c.getColumnIndex(OpenableColumns.SIZE)
                    if (sizeIdx >= 0 && !c.isNull(sizeIdx)) {
                        size = c.getLong(sizeIdx).takeIf { it > 0 }
                    }
                    if (nameIdx >= 0) c.getString(nameIdx) else null
                }
            }
        } catch (_: Exception) {
            null
        } ?: uri.lastPathSegment
        if (raw.isNullOrEmpty()) return null
        val name = raw.replace("/", "_").replace("\\", "_").trim()
        return if (name.isEmpty()) null else SourceInfo(name, size)
    }

    private fun resolveDataPath(context: Context, uri: Uri): String? {
        return try {
            val projection = arrayOf(MediaStore.MediaColumns.DATA)
            context.contentResolver.query(uri, projection, null, null, null)?.use { c ->
                if (!c.moveToFirst()) {
                    null
                } else {
                    val idx = c.getColumnIndex(MediaStore.MediaColumns.DATA)
                    if (idx >= 0) c.getString(idx)?.takeIf { it.isNotEmpty() } else null
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun copy(context: Context, uri: Uri, name: String, sourceSize: Long?): CopyResult {
        if (Build.VERSION.SDK_INT >= 29) {
            val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
            // Never delete a pre-existing MediaStore row. A row left pending
            // by an interrupted copy backs a real file, so deleting it would
            // remove that file from the device. Reuse the pending row instead.
            val projection = arrayOf(
                MediaStore.MediaColumns._ID,
                MediaStore.MediaColumns.IS_PENDING,
                MediaStore.MediaColumns.SIZE,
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
                    val sizeIdx = cursor.getColumnIndex(MediaStore.MediaColumns.SIZE)
                    val rowSize = if (sizeIdx >= 0 && !cursor.isNull(sizeIdx)) {
                        cursor.getLong(sizeIdx)
                    } else {
                        0L
                    }
                    // Name alone is not identity: two different songs can
                    // share a file name. A pending row with no size yet is
                    // the interrupted copy of this import, so it may be reused.
                    val sizeMatches = sourceSize == null || rowSize <= 0L || rowSize == sourceSize
                    if (pending == 0) {
                        if (sizeMatches) {
                            committed = true
                            break
                        }
                    } else if (pendingUri == null && sizeMatches) {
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
                return CopyResult(Outcome.COPIED, resolveDataPath(context, target) ?: target.toString())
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
        var target = File(dir, name)
        var suffix = 0
        while (target.exists()) {
            if (sourceSize != null && target.length() == sourceSize) {
                return CopyResult(Outcome.DUPLICATE)
            }
            suffix++
            val dot = name.lastIndexOf('.')
            val candidateName = if (dot > 0) {
                "${name.substring(0, dot)} ($suffix)${name.substring(dot)}"
            } else {
                "$name ($suffix)"
            }
            target = File(dir, candidateName)
        }
        // Copy to a part file first: a failure halfway must not leave a
        // truncated file that later looks like a finished duplicate.
        val partial = File(dir, "${target.name}.part")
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
