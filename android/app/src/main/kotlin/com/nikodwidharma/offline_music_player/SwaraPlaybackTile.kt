package com.nikodwidharma.offline_music_player

import android.content.ComponentName
import android.content.Intent
import android.graphics.drawable.Icon
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.support.v4.media.MediaBrowserCompat
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaControllerCompat
import android.support.v4.media.session.PlaybackStateCompat
import android.view.KeyEvent

/**
 * Quick Settings tile for play/pause. It talks straight to Swara's existing
 * MediaSession, so it needs no Dart code and keeps working when the app is
 * backgrounded. A MediaButton broadcast is the fallback on skins where the
 * MediaBrowser connection is restricted.
 */
class SwaraPlaybackTile : TileService() {
    private var browser: MediaBrowserCompat? = null
    private var controller: MediaControllerCompat? = null

    private var isListening = false

    private val connectionCallback = object : MediaBrowserCompat.ConnectionCallback() {
        override fun onConnected() {
            val token = browser?.sessionToken ?: return
            try {
                controller = MediaControllerCompat(applicationContext, token)
                controller?.registerCallback(controllerCallback)
                updateTile()
            } catch (_: Exception) {
                updateTile()
            }
        }

        override fun onConnectionSuspended() {
            unregisterControllerCallback()
            updateTile()
            if (isListening) browser?.connect()
        }

        override fun onConnectionFailed() {
            unregisterControllerCallback()
            updateTile()
            // MediaBrowser does not retry on its own: re-arm while the tile
            // is visible so a restarted audio service recovers immediately.
            if (isListening) {
                android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                    if (isListening) browser?.connect()
                }, 500)
            }
        }
    }

    private val controllerCallback = object : MediaControllerCompat.Callback() {
        override fun onPlaybackStateChanged(state: PlaybackStateCompat?) = updateTile()
        override fun onMetadataChanged(metadata: MediaMetadataCompat?) = updateTile()
    }

    override fun onStartListening() {
        super.onStartListening()
        isListening = true
        if (browser == null) {
            browser = MediaBrowserCompat(
                this,
                ComponentName(this, "com.ryanheise.audioservice.AudioService"),
                connectionCallback,
                null,
            )
        }
        if (browser?.isConnected == false) browser?.connect() else updateTile()
    }

    private fun unregisterControllerCallback() {
        try {
            controller?.unregisterCallback(controllerCallback)
        } catch (_: Exception) {
        }
        controller = null
    }

    override fun onStopListening() {
        super.onStopListening()
        isListening = false
        unregisterControllerCallback()
        try {
            browser?.disconnect()
        } catch (_: Exception) {
        }
        browser = null
    }

    override fun onClick() {
        super.onClick()
        val action = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
            .getString("flutter.quick_tile_action_v8", "toggle") ?: "toggle"
        if (action == "queue") {
            val intent = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                putExtra("swara_widget_action", "swara.widget.OPEN_QUEUE")
            }
            try {
                if (android.os.Build.VERSION.SDK_INT >= 34) {
                    // The Intent overload throws on Android 14+; the
                    // PendingIntent one is the supported replacement.
                    startActivityAndCollapse(
                        android.app.PendingIntent.getActivity(
                            this,
                            0,
                            intent,
                            android.app.PendingIntent.FLAG_UPDATE_CURRENT or
                                android.app.PendingIntent.FLAG_IMMUTABLE,
                        ),
                    )
                } else {
                    @Suppress("DEPRECATION")
                    startActivityAndCollapse(intent)
                }
            } catch (_: Exception) {
            }
            return
        }
        val c = controller
        if (c != null) {
            when (action) {
                "next" -> c.transportControls.skipToNext()
                "prev" -> c.transportControls.skipToPrevious()
                else -> {
                    val playing = c.playbackState?.state == PlaybackStateCompat.STATE_PLAYING
                    if (playing) c.transportControls.pause() else c.transportControls.play()
                }
            }
        } else {
            // Exported MediaButtonReceiver is always available.
            val intent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                component = ComponentName(
                    applicationContext,
                    "com.ryanheise.audioservice.MediaButtonReceiver",
                )
                putExtra(
                    Intent.EXTRA_KEY_EVENT,
                    KeyEvent(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE),
                )
            }
            try {
                applicationContext.sendBroadcast(intent)
            } catch (_: Exception) {
            }
        }
        updateTile()
    }

    private fun updateTile() {
        val tile = qsTile ?: return
        val state = controller?.playbackState?.state
        val playing = state == PlaybackStateCompat.STATE_PLAYING
        val title = controller?.metadata?.getString(MediaMetadataCompat.METADATA_KEY_TITLE)
        tile.state = if (playing) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = if (!title.isNullOrEmpty()) title else getString(R.string.quick_tile_label)
        tile.icon = Icon.createWithResource(
            this,
            if (playing) R.drawable.ic_quick_tile_pause else R.drawable.ic_quick_tile_play,
        )
        try {
            tile.updateTile()
        } catch (_: Exception) {
        }
    }
}
