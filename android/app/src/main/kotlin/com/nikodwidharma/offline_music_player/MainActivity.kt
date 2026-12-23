package com.nikodwidharma.offline_music_player

import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.RejectedExecutionException

// AudioServiceFragmentActivity is the stable variant of the audio_service
// activity: the plain AudioServiceActivity crashed right after the
// notification was created on some devices (especially custom ROMs and
// skins such as XOS, MIUI). It extends FlutterFragmentActivity and needs a
// Theme.AppCompat descendant theme (see values/styles.xml).
class MainActivity : AudioServiceFragmentActivity() {
    private var widgetChannel: MethodChannel? = null
    private var shareChannel: MethodChannel? = null
    private var iconChannel: MethodChannel? = null
    private var spotifyChannel: MethodChannel? = null

    companion object {
        // Engine-scoped, not activity-scoped. The audio service keeps the
        // engine and the Dart isolate alive after this activity is destroyed,
        // and Dart arms each handler once per isolate, not once per activity.
        // A recreated activity must see them as already armed, or widget
        // taps, shared files and the Spotify redirect stop arriving.
        // The engine identity guards the flags: a replaced engine means a
        // new isolate, and the old readiness must not leak into it.
        private var stateEngine: java.lang.ref.WeakReference<FlutterEngine>? = null
        @Volatile private var flutterHandlerReady = false
        @Volatile private var shareHandlerReady = false
        @Volatile private var spotifyHandlerReady = false
        // Spotify OAuth redirect arrives as an external VIEW intent. It can
        // arrive before Flutter has armed its handler, so it is stashed like
        // widget taps.
        private var pendingSpotifyCallback: Map<String, String>? = null
        private val pendingImportUris = ArrayList<String>()
        private val pendingPlayItems = ArrayList<HashMap<String, String>>()
        // A widget tap that lands before the Flutter handler is armed is kept
        // here instead of being dropped; getInitialAction replays it.
        private var pendingWidgetAction: String? = null
        // Widget rebinds touch RemoteViews and the widget manager; keep that
        // off the main looper. Process-scoped: playback keeps the engine alive
        // after the activity is gone, so the widget must keep updating.
        private val widgetExecutor =
            java.util.concurrent.Executors.newSingleThreadExecutor()
        // Shared-file intents resolve provider URIs with getType and a
        // MediaStore query. A slow cloud or SD-card provider can block on
        // either call, and collectImportIntent runs inside onCreate and
        // onNewIntent, so both calls stay off the main thread here.
        // Single thread on purpose: multi-share order reaches the pending
        // queues in submission order. Process-scoped like the queues,
        // which are companion state too.
        private val intentExecutor =
            java.util.concurrent.Executors.newSingleThreadExecutor()
        // Executor tasks finish by posting their queue mutation here, so
        // pendingPlayItems and pendingImportUris are only ever touched on
        // the main thread, exactly as deliverPending expects.
        private val mainHandler =
            android.os.Handler(android.os.Looper.getMainLooper())
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // Android 12+ native splash (navy tile, brand glyph); a no-op on
        // older devices, which fall back to LaunchTheme's windowBackground.
        // Cross-fade the system splash over the Flutter frame instead of
        // cutting abruptly to it.
        installSplashScreen().setOnExitAnimationListener { splash ->
            splash.view.animate()
                .alpha(0f)
                .setDuration(120)
                .withEndAction { splash.remove() }
                .start()
        }
        super.onCreate(savedInstanceState)
        // Only collect here. On a fresh launch the Flutter fragment is
        // attached asynchronously, so no channel exists yet; delivery happens
        // at the end of configureFlutterEngine (live isolate) or through
        // getInitialAction / getInitialImport / getInitialCallback (new one).
        collectImportIntent(intent)
        collectSpotifyIntent(intent)
        collectWidgetAction(intent)
    }

    // A widget tap reaches the activity as an intent extra. Keep it in the
    // shared slot and strip the extra: it is only transport and must not
    // replay on a later relaunch.
    private fun collectWidgetAction(intent: android.content.Intent?) {
        if (intent == null) return
        val action = intent.getStringExtra("swara_widget_action") ?: return
        intent.removeExtra("swara_widget_action")
        // The first unhandled tap wins; a second overwriting it would
        // silently discard the user's first intent.
        if (pendingWidgetAction == null) pendingWidgetAction = action
    }

    // Send stashed work once both the channel and the Dart handler exist.
    // A live isolate never calls getInitial* again, so this is its only
    // delivery path after the activity was recreated.
    private fun deliverPending() {
        if (widgetChannel != null && flutterHandlerReady) {
            val action = pendingWidgetAction
            if (action != null) {
                pendingWidgetAction = null
                widgetChannel?.invokeMethod("onWidgetAction", action)
            }
        }
        if (shareChannel != null && shareHandlerReady &&
            pendingImportUris.isNotEmpty()
        ) {
            val uris = ArrayList(pendingImportUris)
            pendingImportUris.clear()
            shareChannel?.invokeMethod("onImportUris", uris)
        }
        if (shareChannel != null && shareHandlerReady &&
            pendingPlayItems.isNotEmpty()
        ) {
            val items = ArrayList(pendingPlayItems)
            pendingPlayItems.clear()
            shareChannel?.invokeMethod("onPlayUris", items)
        }
        if (spotifyChannel != null && spotifyHandlerReady) {
            val callback = pendingSpotifyCallback
            if (callback != null) {
                pendingSpotifyCallback = null
                spotifyChannel?.invokeMethod("onSpotifyCallback", callback)
            }
        }
    }

    private fun collectSpotifyIntent(intent: android.content.Intent?) {
        val data = intent?.data ?: return
        if (data.scheme != "swara" || data.host != "spotify-callback") return
        val callback = HashMap<String, String>()
        data.getQueryParameter("code")?.let { callback["code"] = it }
        data.getQueryParameter("state")?.let { callback["state"] = it }
        data.getQueryParameter("error")?.let { callback["error"] = it }
        pendingSpotifyCallback = callback
        // Consume the redirect so a later cold start does not replay it.
        intent.data = null
    }

    private fun resolveAudioPath(uri: android.net.Uri): String? {
        if (uri.scheme == "file") {
            return uri.path?.takeIf { it.isNotEmpty() }
        }
        return try {
            val projection = arrayOf(android.provider.MediaStore.MediaColumns.DATA)
            // Runs on the intent executor; the application resolver keeps
            // the task from holding the activity after it is destroyed.
            applicationContext.contentResolver.query(uri, projection, null, null, null)?.use { c ->
                if (!c.moveToFirst()) {
                    null
                } else {
                    val idx = c.getColumnIndex(android.provider.MediaStore.MediaColumns.DATA)
                    if (idx >= 0) c.getString(idx)?.takeIf { it.isNotEmpty() } else null
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun collectImportIntent(intent: android.content.Intent?) {
        if (intent == null) return
        val action = intent.action ?: return
        val uris = ArrayList<android.net.Uri>()
        if (action == android.content.Intent.ACTION_VIEW) {
            // Only real audio documents. The Spotify OAuth redirect is also a
            // VIEW intent and must never be queued as an import.
            val data = intent.data
            if (data != null && (data.scheme == "content" || data.scheme == "file")) {
                uris.add(data)
            }
        } else if (action == android.content.Intent.ACTION_SEND ||
            action == android.content.Intent.ACTION_SEND_MULTIPLE
        ) {
            intent.clipData?.let { clip ->
                // A SEND intent may carry text or intent items whose uri is
                // null; adding them would NPE below.
                for (i in 0 until clip.itemCount) {
                    clip.getItemAt(i).uri?.let { uris.add(it) }
                }
            } ?: intent.data?.let { uris.add(it) }
            if (uris.isEmpty()) {
                try {
                    @Suppress("DEPRECATION")
                    val extra = intent.getParcelableExtra<android.os.Parcelable>(
                        android.content.Intent.EXTRA_STREAM)
                    when (extra) {
                        is android.net.Uri -> uris.add(extra)
                        is Iterable<*> -> uris.addAll(
                            extra.filterIsInstance<android.net.Uri>())
                    }
                } catch (_: Exception) {
                    // Ignore malformed share extras.
                }
            }
        }
        val isView = action == android.content.Intent.ACTION_VIEW
        // Read once here: the payload stripping below mutates this intent
        // on the main thread while executor tasks are still running.
        val intentFlags = intent.flags
        for (uri in uris) {
            // Every provider call below (getType, the MediaStore query,
            // persistable grants) can block on a slow provider, and this
            // runs inside onCreate/onNewIntent. They run on the intent
            // executor instead; each task posts its queue mutation back
            // to the main handler and re-runs deliverPending there, so
            // queued work still drains in order once the channel is armed.
            try {
                intentExecutor.execute {
                    // An explicit intent from another app bypasses the
                    // manifest mime filter. Only audio documents are
                    // imported; an unknown type is left to the extension
                    // allowlist in SwaraAudioImport.
                    var skip = false
                    if (uri.scheme == "content") {
                        val type = try {
                            applicationContext.contentResolver.getType(uri)
                        } catch (_: Exception) {
                            null
                        }
                        if (type != null && !type.startsWith("audio/")) skip = true
                    }
                    if (!skip) {
                        if (isView) {
                            // Opening one file should play it, not copy it
                            // into the library. Resolve a real path when
                            // the provider offers one; Dart plays that song
                            // directly and only falls back to an import for
                            // providers that do not expose a path.
                            val resolvedPath = resolveAudioPath(uri)
                            if (resolvedPath == null && uri.scheme == "content") {
                                val flags = intentFlags and
                                    android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION
                                if (flags != 0) {
                                    try {
                                        applicationContext.contentResolver.takePersistableUriPermission(uri, flags)
                                    } catch (_: Exception) {
                                        // The fallback import reads immediately, so this
                                        // is not fatal.
                                    }
                                }
                            }
                            mainHandler.post {
                                val item = HashMap<String, String>()
                                item["uri"] = uri.toString()
                                item["path"] = resolvedPath ?: ""
                                if (pendingPlayItems.none { it["uri"] == item["uri"] }) {
                                    pendingPlayItems.add(item)
                                }
                                deliverPending()
                            }
                        } else {
                            // Import only reads the shared file; never take a write grant.
                            val flags = intentFlags and
                                android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION
                            if (flags != 0 && uri.scheme == "content") {
                                try {
                                    applicationContext.contentResolver.takePersistableUriPermission(uri, flags)
                                } catch (_: Exception) {
                                    // Some providers refuse persistable grants; the copy reads
                                    // immediately, so this is not fatal.
                                }
                            }
                            val value = uri.toString()
                            mainHandler.post {
                                if (!pendingImportUris.contains(value)) {
                                    pendingImportUris.add(value)
                                }
                                deliverPending()
                            }
                        }
                    }
                }
            } catch (_: RejectedExecutionException) {
                // Executor is shut down; this uri cannot be queued anymore.
            }
        }
        if (uris.isNotEmpty()) {
            // Drop the payload from our intent copy: a re-delivery to this
            // activity (onNewIntent, in-process task relaunch) cannot import
            // it twice. The system keeps its own ActivityRecord copy, so a
            // relaunch after process death still re-delivers it; the import
            // duplicate guard handles that case.
            intent.data = null
            intent.clipData = null
            intent.removeExtra(android.content.Intent.EXTRA_STREAM)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (stateEngine?.get() !== flutterEngine) {
            // A replaced engine means a new Dart isolate: nothing is armed
            // until it says so, and the old readiness must not leak in.
            stateEngine = java.lang.ref.WeakReference(flutterEngine)
            flutterHandlerReady = false
            shareHandlerReady = false
            spotifyHandlerReady = false
        }
        // Register our in-app effect helpers (native equalizer, audio effect
        // session broadcasts, noisy listener). External plugins are added by
        // the generated plugin registrant; this one is ours.
        flutterEngine.plugins.add(SwaraAudioEffects())
        flutterEngine.plugins.add(SwaraFileRename())
        // Home screen widget: Dart pushes title/artist/playing on every
        // playback change, and the native side keeps the widget up to date.
        // The reverse direction is used for button taps coming back in.
        widgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "swara/widget",
        ).apply {
            setMethodCallHandler { call, result ->
                val args = call.arguments as? Map<*, *>
                when (call.method) {
                    "updateWidget" -> {
                        val title = args?.get("title") as? String ?: "Swara"
                        val artist = args?.get("artist") as? String ?: ""
                        val playing = args?.get("playing") as? Boolean ?: false
                        val artPath = args?.get("artPath") as? String
                        val positionMs = (args?.get("positionMs") as? Number)?.toLong() ?: 0L
                        val durationMs = (args?.get("durationMs") as? Number)?.toLong() ?: 0L
                        val favorite = args?.get("favorite") as? Boolean ?: false
                        val nextTitle = args?.get("nextTitle") as? String ?: ""
                        val queueJson = args?.get("queueJson") as? String ?: "[]"
                        val queueLength = (args?.get("queueLength") as? Number)?.toInt() ?: 5
                        val compact = args?.get("compact") as? Boolean ?: false
                        // Caching and rebinds run on a background thread. The
                        // executor is process-scoped so widget updates keep
                        // working after the activity is destroyed; the catch
                        // only covers the process shutting down.
                        try {
                            widgetExecutor.execute {
                                SwaraWidgetProvider.updateAll(
                                    applicationContext,
                                    title,
                                    artist,
                                    playing,
                                    artPath,
                                    positionMs,
                                    durationMs,
                                    favorite,
                                    nextTitle,
                                    queueJson,
                                    queueLength,
                                    compact,
                                )
                            }
                        } catch (_: RejectedExecutionException) {
                            // Executor is shut down (activity is finishing).
                        }
                        result.success(null)
                    }
                    "clearArtMemo" -> {
                        SwaraWidgetProvider.invalidateArt()
                        result.success(null)
                    }
                    "getWidgetIds" -> {
                        result.success(
                            SwaraWidgetProvider.getWidgetIds(applicationContext).toList())
                    }
                    "getWidgetConfig" -> {
                        val id = (args?.get("id") as? Number)?.toInt() ?: -1
                        val prefs = applicationContext.getSharedPreferences(
                            SwaraWidgetProvider.PREFS, android.content.Context.MODE_PRIVATE)
                        result.success(mapOf(
                            "length" to prefs.getInt(
                                "widget_queue_len_v5_$id", prefs.getInt("widget_queue_len_v5", 5)),
                            "compact" to prefs.getBoolean(
                                "widget_compact_v5_$id", prefs.getBoolean("widget_compact_v5", false)),
                        ))
                    }
                    "setWidgetConfig" -> {
                        val id = (args?.get("id") as? Number)?.toInt() ?: -1
                        val length = (args?.get("length") as? Number)?.toInt() ?: 5
                        val compact = args?.get("compact") as? Boolean ?: false
                        if (id >= 0) {
                            SwaraWidgetProvider.setWidgetConfig(
                                applicationContext, id, length, compact)
                        }
                        result.success(null)
                    }
                    "getInitialAction" -> {
                        // Replay the widget tap that cold-started the app;
                        // consume it so a restart never double-fires it.
                        // Also drains a tap that arrived before Flutter's
                        // handler was armed.
                        val action = pendingWidgetAction
                            ?: intent?.getStringExtra("swara_widget_action")
                        pendingWidgetAction = null
                        intent?.removeExtra("swara_widget_action")
                        result.success(action)
                    }
                    "notifyHandlerReady" -> {
                        // Flutter arms its Dart-side handler only at a
                        // post-frame callback; forward taps only after this.
                        flutterHandlerReady = true
                        deliverPending()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        // Audio files shared from other apps are copied into Music/Swara Imports.
        shareChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "swara/share_import",
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialImport" -> {
                        val uris = ArrayList(pendingImportUris)
                        pendingImportUris.clear()
                        result.success(uris)
                    }
                    "getInitialPlay" -> {
                        val items = ArrayList(pendingPlayItems)
                        pendingPlayItems.clear()
                        result.success(items)
                    }
                    "notifyHandlerReady" -> {
                        shareHandlerReady = true
                        deliverPending()
                        result.success(null)
                    }
                    "importAudioFiles" -> {
                        @Suppress("UNCHECKED_CAST")
                        val uris = (call.arguments as? List<String>) ?: emptyList()
                        val parsed = uris.mapNotNull {
                            try { android.net.Uri.parse(it) } catch (_: Exception) { null }
                        }
                        SwaraAudioImport.import(applicationContext, parsed) { data ->
                            // The copies are done, so the persistable read
                            // grants taken at share time are no longer needed
                            // and would otherwise pile up against the
                            // system's per-app limit.
                            for (uri in parsed) {
                                try {
                                    applicationContext.contentResolver
                                        .releasePersistableUriPermission(
                                            uri,
                                            android.content.Intent
                                                .FLAG_GRANT_READ_URI_PERMISSION,
                                        )
                                } catch (_: Exception) {
                                    // No persisted grant for this uri.
                                }
                            }
                            result.success(data)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
        // Spotify OAuth redirect. Flutter exchanges the code for a token.
        spotifyChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "swara/spotify",
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "notifyHandlerReady" -> {
                        spotifyHandlerReady = true
                        deliverPending()
                        result.success(null)
                    }
                    "getInitialCallback" -> {
                        val pending = pendingSpotifyCallback
                        pendingSpotifyCallback = null
                        result.success(pending)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        // Home-screen icon variants. Only one launcher entry stays enabled.
        iconChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "swara/app_icon",
        ).apply {
            setMethodCallHandler { call, result ->
                if (call.method != "setIcon") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val key = call.argument<String>("key") ?: "default"
                val pm = packageManager
                val aliases = mapOf(
                    "default" to "$packageName.AliasDefault",
                    "wave" to "$packageName.AliasWave",
                    "note" to "$packageName.AliasNote",
                )
                val flags = android.content.pm.PackageManager.DONT_KILL_APP
                try {
                    // The map values are the real alias class names; the keys
                    // are only the Dart side names. Comparing or building a
                    // ComponentName from a key ("default") never matches a
                    // manifest alias, so every variant stayed untouched.
                    val desired = aliases[key] ?: aliases.getValue("default")
                    // Enable the desired alias first: disabling the current
                    // one before enabling the new one leaves a window with
                    // no enabled launcher entry at all.
                    pm.setComponentEnabledSetting(
                        android.content.ComponentName(this@MainActivity, desired),
                        android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                        flags,
                    )
                    for ((_, componentClass) in aliases) {
                        if (componentClass == desired) continue
                        pm.setComponentEnabledSetting(
                            android.content.ComponentName(this@MainActivity, componentClass),
                            android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                            flags,
                        )
                    }
                    result.success(null)
                } catch (e: Exception) {
                    result.error("icon_failed", e.message, null)
                }
            }
        }
        // Deliver whatever was stashed while no channel existed. On a new
        // isolate nothing is armed yet, so getInitial* pulls it instead.
        deliverPending()
    }

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        collectImportIntent(intent)
        collectSpotifyIntent(intent)
        collectWidgetAction(intent)
        // The activity is alive, so its channels exist: deliver what is armed.
        deliverPending()
    }
}
