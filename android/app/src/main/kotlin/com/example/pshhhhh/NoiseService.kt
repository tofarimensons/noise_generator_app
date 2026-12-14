package com.example.pshhhhh

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.IBinder

/**
 * Keeps noise playing with the screen off and the app in the background, and
 * shows the media notification (app name, noise name, play/pause). While
 * paused, the notification stays but can be swiped away, which stops the
 * service. Playback itself is in [NoiseEngine].
 */
class NoiseService : Service() {
    companion object {
        private const val CHANNEL = "playback"
        private const val NOTIFICATION_ID = 1
        private const val ACTION_TOGGLE = "com.example.pshhhhh.TOGGLE"
        private const val ACTION_DISMISS = "com.example.pshhhhh.DISMISS"

        fun start(context: Context) {
            context.startForegroundService(Intent(context, NoiseService::class.java))
        }
    }

    private lateinit var session: MediaSession
    private val onChange: () -> Unit = { update() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        NoiseEngine.init(this)
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL, "Playback", NotificationManager.IMPORTANCE_LOW).apply {
                setShowBadge(false)
            }
        )
        session = MediaSession(this, "pshhhhh").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() = NoiseEngine.play()
                override fun onPause() = NoiseEngine.pause()
                override fun onStop() = NoiseEngine.pause()
            })
            isActive = true
        }
        NoiseEngine.addListener(onChange)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_DISMISS) {
            // The paused notification was swiped away.
            if (!NoiseEngine.playing) stopSelf()
            return START_NOT_STICKY
        }
        // Every other start comes from startForegroundService, which must be
        // followed by startForeground.
        goForeground()
        if (intent?.action == ACTION_TOGGLE) NoiseEngine.toggle()
        update()
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        NoiseEngine.removeListener(onChange)
        session.release()
        super.onDestroy()
    }

    private fun goForeground() {
        val n = notification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIFICATION_ID, n)
        }
    }

    /** Follows the engine: foreground while playing, dismissible while paused. */
    private fun update() {
        val playing = NoiseEngine.playing
        session.setPlaybackState(
            PlaybackState.Builder()
                .setActions(PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_PLAY_PAUSE)
                .setState(if (playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED, PlaybackState.PLAYBACK_POSITION_UNKNOWN, 1f)
                .build()
        )
        session.setMetadata(
            MediaMetadata.Builder()
                .putString(MediaMetadata.METADATA_KEY_TITLE, NoiseEngine.title)
                .putString(MediaMetadata.METADATA_KEY_ARTIST, getString(R.string.app_name))
                .build()
        )
        if (playing) {
            goForeground()
        } else {
            stopForeground(STOP_FOREGROUND_DETACH)
            getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, notification())
        }
    }

    private fun notification(): Notification {
        val playing = NoiseEngine.playing
        val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        val toggle = PendingIntent.getForegroundService(
            this, 1, Intent(this, NoiseService::class.java).setAction(ACTION_TOGGLE), flags
        )
        val dismiss = PendingIntent.getService(
            this, 2, Intent(this, NoiseService::class.java).setAction(ACTION_DISMISS), flags
        )
        val open = PendingIntent.getActivity(
            this, 3, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), flags
        )
        val action = Notification.Action.Builder(
            android.graphics.drawable.Icon.createWithResource(this, if (playing) R.drawable.ic_pause else R.drawable.ic_play),
            if (playing) "Pause" else "Play",
            toggle,
        ).build()
        return Notification.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_noise)
            .setContentTitle(getString(R.string.app_name))
            .setContentText(NoiseEngine.title)
            .setContentIntent(open)
            .setDeleteIntent(dismiss)
            .setOngoing(playing)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(action)
            .setStyle(Notification.MediaStyle().setMediaSession(session.sessionToken).setShowActionsInCompactView(0))
            .build()
    }
}
