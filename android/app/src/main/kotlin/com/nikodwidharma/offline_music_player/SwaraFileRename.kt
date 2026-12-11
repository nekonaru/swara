package com.nikodwidharma.offline_music_player

import android.app.Activity
import android.content.Context
import android.content.ContentUris
import java.io.FileOutputStream
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.media.MediaScannerConnection
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Renames the actual music file, not just our database title.
 *
 * API 26-29 uses File.renameTo with WRITE_EXTERNAL_STORAGE. API 30+ uses
 * MediaStore.createWriteRequest so the user grants write access to that one
 * item, then updates DISPLAY_NAME. SAF cannot rename in place, so it is not
 * used here.
 */
class SwaraFileRename : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware {
    private lateinit var channel: MethodChannel
    private var context: Context? = null
    private var activity: Activity? = null
    private var binding: ActivityPluginBinding? = null
    private val executor = Executors.newSingleThreadExecutor()

    private var pendingResult: MethodChannel.Result? = null
    private var pendingId: Int? = null
    private var pendingNewName: String? = null
    private var pendingOldPath: String? = null
    private var pendingUri: Uri? = null

    // Tag writes use a separate request code and result slot so a concurrent
    // rename consent cannot complete the wrong Dart future.
    private var pendingTagsResult: MethodChannel.Result? = null
    private var pendingTagsId: Int? = null
    private var pendingTagsPath: String? = null
    private var pendingTagsUri: Uri? = null
    private var pendingTagsValues: android.content.ContentValues? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        context = null
        // The engine owns this plugin: leaving the thread alive leaks one
        // per hot restart or cached engine.
        executor.shutdown()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        this.activity = binding.activity
        this.binding = binding
        binding.addActivityResultListener(this::onActivityResult)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        binding?.removeActivityResultListener(this::onActivityResult)
        failPending("activity_gone")
        activity = null
        binding = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        this.activity = binding.activity
        this.binding = binding
        binding.addActivityResultListener(this::onActivityResult)
    }

    override fun onDetachedFromActivity() {
        binding?.removeActivityResultListener(this::onActivityResult)
        failPending("activity_gone")
        activity = null
        binding = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "getSdkInt") {
            result.success(Build.VERSION.SDK_INT)
            return
        }
        if (call.method == "folderArt") {
            handleFolderArt(call, result)
            return
        }
        if (call.method == "writeTags") {
            handleWriteTags(call, result)
            return
        }
        if (call.method != "rename") {
            result.notImplemented()
            return
        }
        val id = call.argument<Int>("id")
        val oldPath = call.argument<String>("oldPath")
        val newDisplayName = call.argument<String>("newDisplayName")?.trim()
        if (id == null || oldPath.isNullOrEmpty() || newDisplayName.isNullOrEmpty()) {
            result.error("failed", "Missing rename arguments", null)
            return
        }
        val appContext = context
        if (appContext == null) {
            result.error("failed", "Plugin not attached", null)
            return
        }
        if (newDisplayName.contains('/') || newDisplayName.contains('\\')) {
            result.error("failed", "Invalid display name", null)
            return
        }

        val oldFile = File(oldPath)
        val parent = oldFile.parent
        if (parent.isNullOrEmpty()) {
            result.error("failed", "Missing parent directory", null)
            return
        }
        val newPath = File(parent, newDisplayName).absolutePath
        if (newPath == oldPath) {
            success(result, id, newPath, newDisplayName)
            return
        }
        if (File(newPath).exists()) {
            result.error("target_exists", "Target file already exists", null)
            return
        }

        // API 29 has MediaStore but not createWriteRequest (API 30+).
        // requestScopedWrite handles both consent models.
        if (Build.VERSION.SDK_INT >= 29) {
            requestScopedWrite(appContext, id, oldPath, newPath, newDisplayName, result)
        } else {
            executor.execute {
                try {
                    if (ContextCompat.checkSelfPermission(
                            appContext,
                            android.Manifest.permission.WRITE_EXTERNAL_STORAGE,
                        ) != PackageManager.PERMISSION_GRANTED
                    ) {
                        result.error("no_permission", "Write permission missing", null)
                        return@execute
                    }
                    val renamed = oldFile.renameTo(File(newPath))
                    if (!renamed) {
                        result.error("failed", "File rename failed", null)
                        return@execute
                    }
                    try {
                        MediaScannerConnection.scanFile(
                            appContext,
                            arrayOf(oldPath, newPath),
                            null,
                            null,
                        )
                    } catch (_: Exception) {
                        // The file is already renamed; rescan is best effort.
                    }
                    postToMain { success(result, id, newPath, newDisplayName) }
                } catch (e: Exception) {
                    // An uncaught exception on this executor would kill the
                    // process and leave the Dart future pending forever.
                    result.error("failed", e.message ?: "Rename failed", null)
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun requestScopedWrite(
        context: Context,
        id: Int,
        oldPath: String,
        newPath: String,
        newDisplayName: String,
        result: MethodChannel.Result,
    ) {
        val resolver = context.contentResolver
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(MediaStore.MediaColumns._ID, MediaStore.MediaColumns.DISPLAY_NAME)
        val selection = "${MediaStore.MediaColumns.DATA}=?"
        // This lookup runs on the main thread: a provider failure here must
        // answer the Dart future, not crash the method channel handler.
        val uri: Uri? = try {
            val cursor = resolver.query(collection, projection, selection, arrayOf(oldPath), null)
            cursor?.use { c ->
                if (c.moveToFirst()) {
                    val column = c.getColumnIndex(MediaStore.MediaColumns._ID)
                    if (column >= 0) {
                        MediaStore.Audio.Media.getContentUriForPath(oldPath)
                            ?.buildUpon()
                            ?.appendEncodedPath(c.getLong(column).toString())
                            ?.build()
                    } else null
                } else null
            }
        } catch (e: Exception) {
            result.error("failed", e.message ?: "MediaStore lookup failed", null)
            return
        }
        if (uri == null) {
            result.error("not_found", "MediaStore row not found", null)
            return
        }
        if (Build.VERSION.SDK_INT == 29) {
            // The write permission was granted by the Dart preflight.
            executor.execute {
                try {
                    val values = android.content.ContentValues().apply {
                        put(MediaStore.MediaColumns.DISPLAY_NAME, newDisplayName)
                        put(MediaStore.Audio.Media.TITLE, newDisplayName.substringBeforeLast('.'))
                    }
                    val updated = try {
                        resolver.update(uri, values, null, null)
                    } catch (e: Exception) {
                        result.error("failed", e.message ?: "MediaStore update failed", null)
                        return@execute
                    }
                    if (updated <= 0) {
                        result.error("update_failed", "MediaStore update failed", null)
                    } else {
                        try {
                            MediaScannerConnection.scanFile(
                                context, arrayOf(oldPath, newPath), null, null)
                        } catch (_: Exception) {
                            // The row is already updated; rescan is best effort.
                        }
                        var actualName = newDisplayName
                        val check = resolver.query(uri,
                            arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)
                        check?.use { c ->
                            if (c.moveToFirst()) {
                                val idx = c.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)
                                if (idx >= 0) actualName = c.getString(idx)
                            }
                        }
                        val parent = File(oldPath).parent ?: ""
                        val actualPath = File(parent, actualName).absolutePath
                        postToMain {
                            success(result, id, actualPath, actualName)
                        }
                    }
                } catch (e: Exception) {
                    // Never let a provider failure crash the process.
                    result.error("failed", e.message ?: "Rename failed", null)
                }
            }
            return
        }
        val request = try {
            MediaStore.createWriteRequest(resolver, listOf(uri))
        } catch (e: Exception) {
            result.error("failed", e.message ?: "Could not request write access", null)
            return
        }
        val currentActivity = activity
        if (currentActivity == null) {
            result.error("activity_gone", "No activity to show consent", null)
            return
        }
        // One consent at a time: a second request would overwrite the pending
        // slot and strand the first Dart future forever.
        if (pendingResult != null) {
            result.error("busy", "Another rename is waiting for consent", null)
            return
        }
        pendingResult = result
        pendingId = id
        pendingNewName = newDisplayName
        pendingOldPath = oldPath
        pendingUri = uri
        try {
            currentActivity.startIntentSenderForResult(
                request.intentSender,
                REQUEST_WRITE,
                null,
                0,
                0,
                0,
                null,
            )
        } catch (e: Exception) {
            clearPending()
            result.error("failed", e.message ?: "Could not start consent", null)
        }
    }

    private fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == REQUEST_WRITE_TAGS) {
            val result = pendingTagsResult ?: return true
            val id = pendingTagsId
            val path = pendingTagsPath
            val uri = pendingTagsUri
            val values = pendingTagsValues
            val fields = listOfNotNull(
                if (values?.getAsString(MediaStore.Audio.Media.TITLE) != null) "title" else null,
                if (values?.getAsString(MediaStore.Audio.Media.ARTIST) != null) "artist" else null,
                if (values?.getAsString(MediaStore.Audio.Media.ALBUM) != null) "album" else null,
            )
            clearTagsPending()
            if (resultCode != Activity.RESULT_OK || id == null || path == null) {
                result.error("consent_denied", "Write consent denied", null)
                return true
            }
            // Capture the context now: the field is nulled when the engine
            // detaches, which can race this executor task.
            val tagsContext = context
            if (tagsContext == null) {
                result.error("failed", "Plugin not attached", null)
                return true
            }
            executor.execute {
                val updated = try {
                    if (uri != null && values != null) {
                        tagsContext.contentResolver.update(uri, values, null, null)
                    } else 0
                } catch (e: Exception) {
                    result.error("failed", e.message ?: "Tag update failed", null)
                    return@execute
                }
                if (updated <= 0) {
                    result.error("update_failed", "Tag update failed", null)
                } else {
                    try {
                        MediaScannerConnection.scanFile(tagsContext, arrayOf(path), null, null)
                    } catch (_: Exception) {
                        // The row is already updated; rescan is best effort.
                    }
                    postToMain {
                        result.success(mapOf("id" to id, "fields" to fields))
                    }
                }
            }
            return true
        }
        if (requestCode != REQUEST_WRITE) return false
        val result = pendingResult ?: return true
        val id = pendingId
        val newName = pendingNewName
        val oldPath = pendingOldPath
        val targetUri = pendingUri
        clearPending()
        if (resultCode != Activity.RESULT_OK || id == null || newName.isNullOrEmpty() || oldPath.isNullOrEmpty()) {
            result.error("consent_denied", "Write consent denied", null)
            return true
        }
        val appContext = context
        if (appContext == null) {
            result.error("failed", "Plugin not attached", null)
            return true
        }
        executor.execute {
          try {
            val values = android.content.ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, newName)
                put(MediaStore.Audio.Media.TITLE, newName.substringBeforeLast('.'))
            }
            val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
            @Suppress("DEPRECATION")
            val selection = "${MediaStore.MediaColumns.DATA}=?"
            val updated = if (targetUri != null) {
                appContext.contentResolver.update(targetUri, values, null, null)
            } else {
                appContext.contentResolver.update(
                    collection,
                    values,
                    selection,
                    arrayOf(oldPath),
                )
            }
            if (updated <= 0) {
                result.error("failed", "MediaStore update failed", null)
                return@execute
            }
            @Suppress("DEPRECATION")
            val cursor = appContext.contentResolver.query(
                collection,
                arrayOf(MediaStore.MediaColumns.DISPLAY_NAME),
                selection,
                arrayOf(oldPath),
                null,
            )
            val actualName = cursor?.use { c ->
                if (c.moveToFirst()) {
                    val idx = c.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)
                    if (idx >= 0) c.getString(idx) else newName
                } else newName
            } ?: newName
            val parent = File(oldPath).parent ?: ""
            val newPath = File(parent, actualName).absolutePath
            postToMain { success(result, id, newPath, actualName) }
          } catch (e: Exception) {
            // A provider failure here must still answer the Dart future;
            // an uncaught executor exception would strand it forever.
            postToMain {
                result.error("failed", e.message ?: "MediaStore update failed", null)
            }
          }
        }
        return true
    }

    private fun failPending(code: String) {
        pendingResult?.error(code, "Rename interrupted", null)
        pendingTagsResult?.error(code, "Tag write interrupted", null)
        clearPending()
        clearTagsPending()
    }

    private fun clearPending() {
        pendingResult = null
        pendingId = null
        pendingNewName = null
        pendingOldPath = null
        pendingUri = null
    }

    // The Context main executor property only exists on API 28+, but minSdk
    // is 26: calling it on Android 8/8.1 throws NoSuchMethodError. A main
    // looper Handler posts the same way on every supported API level.
    private fun postToMain(block: () -> Unit) {
        android.os.Handler(android.os.Looper.getMainLooper()).post(block)
    }

    private fun success(result: MethodChannel.Result, id: Int, path: String, displayName: String) {
        result.success(
            mapOf(
                "id" to id,
                "path" to path,
                "displayName" to displayName,
            )
        )
    }

    private fun handleFolderArt(call: MethodCall, result: MethodChannel.Result) {
        val folderPath = call.argument<String>("folderPath") ?: run {
            result.success(null)
            return
        }
        @Suppress("UNCHECKED_CAST")
        val names = call.argument<List<String>>("names") ?: emptyList()
        val cachePath = call.argument<String>("cachePath") ?: run {
            result.success(null)
            return
        }
        val appContext = context ?: run {
            result.success(null)
            return
        }
        executor.execute {
            var copied = false
            val canReadImages = Build.VERSION.SDK_INT < 33 ||
                ContextCompat.checkSelfPermission(
                    appContext, android.Manifest.permission.READ_MEDIA_IMAGES,
                ) == PackageManager.PERMISSION_GRANTED
            val cacheFile = java.io.File(cachePath)
            val tempFile = java.io.File(cachePath + ".tmp")
            for (name in names) {
                try {
                    if (tempFile.exists()) tempFile.delete()
                    if (Build.VERSION.SDK_INT >= 29) {
                        if (!canReadImages) continue
                        // Query by display name and match the folder tail.
                        // This works on internal storage and SD cards without
                        // hard coding a volume prefix.
                        val collection = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                        val cursor = appContext.contentResolver.query(
                            collection,
                            arrayOf(
                                MediaStore.MediaColumns._ID,
                                MediaStore.MediaColumns.RELATIVE_PATH,
                            ),
                            "${MediaStore.MediaColumns.DISPLAY_NAME}=?",
                            arrayOf(name),
                            null,
                        )
                        val uri = cursor?.use { c ->
                            val idCol = c.getColumnIndex(MediaStore.MediaColumns._ID)
                            val relCol = c.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                            val folder = folderPath.replace('\\', '/').trimEnd('/')
                            var found: Uri? = null
                            while (c.moveToNext()) {
                                val relative = if (relCol >= 0) {
                                    c.getString(relCol)?.replace('\\', '/')?.trimEnd('/') ?: ""
                                } else ""
                                if (relative.isEmpty() || !folder.endsWith(relative)) continue
                                if (idCol < 0) continue
                                found = ContentUris.withAppendedId(collection, c.getLong(idCol))
                                break
                            }
                            found
                        }
                        if (uri == null) continue
                        appContext.contentResolver.openInputStream(uri)?.use { input ->
                            FileOutputStream(tempFile).use { output ->
                                val buffer = ByteArray(8192)
                                while (true) {
                                    val read = input.read(buffer)
                                    if (read <= 0) break
                                    output.write(buffer, 0, read)
                                }
                                output.flush()
                            }
                        } ?: continue
                    } else {
                        val source = java.io.File(folderPath, name)
                        if (!source.exists() || source.length() <= 0) continue
                        source.copyTo(tempFile, overwrite = true)
                    }
                    // Publish the cache file only after a complete copy.
                    if (!tempFile.renameTo(cacheFile)) continue
                    copied = true
                    break
                } catch (_: Exception) {
                    if (tempFile.exists()) tempFile.delete()
                    if (cacheFile.exists()) cacheFile.delete()
                }
            }
            if (!copied && cacheFile.exists()) cacheFile.delete()
            android.os.Handler(android.os.Looper.getMainLooper()).post {
                result.success(if (copied) cachePath else null)
            }
        }
    }

    private fun handleWriteTags(call: MethodCall, result: MethodChannel.Result) {
        if (pendingTagsResult != null) {
            result.error("busy", "Another tag write is in progress", null)
            return
        }
        val id = call.argument<Int>("id")
        val path = call.argument<String>("filePath")
        val title = call.argument<String>("title")?.trim()
        val artist = call.argument<String>("artist")?.trim()
        val album = call.argument<String>("album")?.trim()
        if (id == null || path.isNullOrEmpty() ||
            (title.isNullOrEmpty() && artist.isNullOrEmpty() && album.isNullOrEmpty())
        ) {
            result.error("invalid_args", "Missing tag arguments", null)
            return
        }
        val context = context
        if (context == null) {
            result.error("failed", "Plugin not attached", null)
            return
        }
        val values = android.content.ContentValues().apply {
            if (!title.isNullOrEmpty()) put(MediaStore.Audio.Media.TITLE, title)
            if (!artist.isNullOrEmpty()) put(MediaStore.Audio.Media.ARTIST, artist)
            if (!album.isNullOrEmpty()) put(MediaStore.Audio.Media.ALBUM, album)
        }
        val fields = listOfNotNull(
            if (title.isNullOrEmpty()) null else "title",
            if (artist.isNullOrEmpty()) null else "artist",
            if (album.isNullOrEmpty()) null else "album",
        )
        // Resolve the row by path, like rename does. The local id can be
        // stale after a MediaStore re-id or on a removable volume.
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val uri = if (Build.VERSION.SDK_INT >= 30) {
            try {
                @Suppress("DEPRECATION")
                val tagCursor = context.contentResolver.query(
                    collection,
                    arrayOf(MediaStore.MediaColumns._ID),
                    "${MediaStore.MediaColumns.DATA}=?",
                    arrayOf(path),
                    null,
                )
                tagCursor?.use { c ->
                    if (c.moveToFirst()) {
                        val idx = c.getColumnIndex(MediaStore.MediaColumns._ID)
                        if (idx >= 0) {
                            ContentUris.withAppendedId(collection, c.getLong(idx))
                        } else null
                    } else null
                }
            } catch (e: Exception) {
                result.error("failed", e.message ?: "MediaStore lookup failed", null)
                return
            }
        } else null
        if (uri == null && Build.VERSION.SDK_INT >= 30) {
            result.error("not_found", "MediaStore row not found", null)
            return
        }
        if (Build.VERSION.SDK_INT >= 30) {
            val request = try {
                MediaStore.createWriteRequest(context.contentResolver, listOf(uri))
            } catch (e: Exception) {
                result.error("failed", e.message ?: "Could not request write access", null)
                return
            }
            val currentActivity = activity
            if (currentActivity == null) {
                result.error("activity_gone", "No activity to show consent", null)
                return
            }
            pendingTagsResult = result
            pendingTagsId = id
            pendingTagsPath = path
            pendingTagsUri = uri
            pendingTagsValues = values
            try {
                currentActivity.startIntentSenderForResult(
                    request.intentSender, REQUEST_WRITE_TAGS, null, 0, 0, 0, null)
            } catch (e: Exception) {
                clearTagsPending()
                result.error("failed", e.message ?: "Could not start consent", null)
            }
            return
        }
        executor.execute {
            if (ContextCompat.checkSelfPermission(
                    context, android.Manifest.permission.WRITE_EXTERNAL_STORAGE,
                ) != PackageManager.PERMISSION_GRANTED
            ) {
                result.error("no_permission", "Write permission missing", null)
                return@execute
            }
            val updated = try {
                @Suppress("DEPRECATION")
                context.contentResolver.update(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                    values,
                    "${MediaStore.MediaColumns.DATA}=?",
                    arrayOf(path),
                )
            } catch (e: Exception) {
                result.error("failed", e.message ?: "Tag update failed", null)
                return@execute
            }
            if (updated <= 0) {
                result.error("update_failed", "Tag update failed", null)
                return@execute
            }
            try {
                MediaScannerConnection.scanFile(context, arrayOf(path), null, null)
            } catch (_: Exception) {
                // The row is already updated; rescan is best effort.
            }
            postToMain {
                result.success(mapOf("id" to id, "fields" to fields))
            }
        }
    }

    private fun clearTagsPending() {
        pendingTagsResult = null
        pendingTagsId = null
        pendingTagsPath = null
        pendingTagsUri = null
        pendingTagsValues = null
    }

    companion object {
        const val CHANNEL = "swara/file_rename"
        const val REQUEST_WRITE = 4102
        const val REQUEST_WRITE_TAGS = 4103
    }
}
