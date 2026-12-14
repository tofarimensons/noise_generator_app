package com.example.pshhhhh

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.VolumeShaper
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/**
 * Plays precomputed noise loops. Dart computes each loop once when settings
 * change ("pshhhhh/engine" setLoop); playing only copies that loop into an
 * AudioTrack in 250 ms chunks, so the CPU wakes about 4 times a second.
 *
 * Every loop (or left/right pair in Multi) gets its own AudioTrack. A change
 * while playing crossfades the old track out and the new one in with
 * VolumeShapers, which act at the mixer, so it's heard at once even though
 * about a second of old audio is still queued.
 *
 * Playback state lives here and is mirrored to Dart on "pshhhhh/events" and
 * to [NoiseService]'s notification. It keeps working when no Flutter UI is
 * attached.
 */
object NoiseEngine {
    private const val PLAY_FADE_MS = 150L
    private const val CROSSFADE_MS = 250L

    private val main = Handler(Looper.getMainLooper())
    private lateinit var context: Context
    private lateinit var audio: AudioManager
    private var sink: EventChannel.EventSink? = null
    private val listeners = mutableListOf<() -> Unit>()

    private var voice: Voice? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focusRequest: AudioFocusRequest? = null
    private var resumeOnFocusGain = false
    private var noisyRegistered = false
    private val pauseTrack = Runnable { if (!playing) voice?.pauseTrack() }

    /** Whether noise is playing (or fading in), as the user sees it. */
    var playing = false
        private set

    /** Name shown in the notification. */
    var title = "Custom"
        private set

    val sampleRate: Int by lazy {
        audio.getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)?.toIntOrNull() ?: 48000
    }

    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()

    fun register(appContext: Context, messenger: BinaryMessenger) {
        init(appContext)
        MethodChannel(messenger, "pshhhhh/engine").setMethodCallHandler { call, result ->
            try {
                result.success(handle(call))
            } catch (e: Exception) {
                result.error("engine", e.message ?: e.toString(), null)
            }
        }
        EventChannel(messenger, "pshhhhh/events").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                sink = events
                events.success(state())
            }

            override fun onCancel(arguments: Any?) {
                sink = null
            }
        })
    }

    fun init(appContext: Context) {
        if (::context.isInitialized) return
        context = appContext.applicationContext
        audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    }

    fun addListener(l: () -> Unit) = listeners.add(l)
    fun removeListener(l: () -> Unit) = listeners.remove(l)

    private fun handle(call: MethodCall): Any? = when (call.method) {
        "sampleRate" -> sampleRate
        "state" -> state()
        "setLoop" -> {
            val left = shorts(call.argument<ByteArray>("left")!!)
            val right = call.argument<ByteArray>("right")?.let(::shorts)
            call.argument<String>("title")?.let { setTitle(it) }
            setLoop(left, right)
            null
        }
        "setTitle" -> {
            setTitle(call.argument<String>("title") ?: "Custom")
            null
        }
        "play" -> {
            play()
            null
        }
        "pause" -> {
            pause()
            null
        }
        else -> throw IllegalArgumentException("unknown method ${call.method}")
    }

    private fun shorts(bytes: ByteArray): ShortArray {
        val out = ShortArray(bytes.size / 2)
        ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(out)
        return out
    }

    private fun state() = mapOf("playing" to playing, "hasLoop" to (voice != null))

    private fun changed() {
        sink?.success(state())
        listeners.toList().forEach { it() }
    }

    fun setTitle(name: String) {
        if (name == title) return
        title = name
        changed()
    }

    /** Replaces the loop; crossfades if playing. */
    fun setLoop(left: ShortArray, right: ShortArray?) {
        val next = Voice(left, right, sampleRate, attributes)
        val old = voice
        voice = next
        if (playing) {
            main.removeCallbacks(pauseTrack)
            next.start(CROSSFADE_MS)
            old?.fadeOutAndRelease(CROSSFADE_MS)
        } else {
            old?.release()
        }
        changed()
    }

    fun toggle() = if (playing) pause() else play()

    fun play() {
        val v = voice ?: return
        if (playing) return
        if (!requestFocus()) return
        resumeOnFocusGain = false
        playing = true
        main.removeCallbacks(pauseTrack)
        v.start(PLAY_FADE_MS)
        acquireWakeLock()
        registerNoisy()
        NoiseService.start(context)
        changed()
    }

    /** Pauses. [keepFocus] is set for a temporary focus loss we resume from. */
    fun pause(keepFocus: Boolean = false) {
        if (!playing) return
        playing = false
        voice?.fadeOut(PLAY_FADE_MS)
        main.removeCallbacks(pauseTrack)
        main.postDelayed(pauseTrack, PLAY_FADE_MS + 30)
        releaseWakeLock()
        unregisterNoisy()
        if (!keepFocus) abandonFocus()
        changed()
    }

    // --- Audio focus --------------------------------------------------------

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                resumeOnFocusGain = false
                pause()
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                if (playing) {
                    resumeOnFocusGain = true
                    pause(keepFocus = true)
                }
            }
            AudioManager.AUDIOFOCUS_GAIN -> if (resumeOnFocusGain) {
                resumeOnFocusGain = false
                play()
            }
            // AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK: Android lowers the volume itself.
        }
    }

    private fun requestFocus(): Boolean {
        val request = focusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
            .setAudioAttributes(attributes)
            .setOnAudioFocusChangeListener(focusListener, main)
            .build()
            .also { focusRequest = it }
        return audio.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun abandonFocus() {
        focusRequest?.let { audio.abandonAudioFocusRequest(it) }
    }

    // --- Headphones unplugged / Bluetooth disconnected -----------------------

    private val noisyReceiver = object : BroadcastReceiver() {
        override fun onReceive(c: Context, intent: Intent) {
            if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) pause()
        }
    }

    private fun registerNoisy() {
        if (noisyRegistered) return
        context.registerReceiver(noisyReceiver, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
        noisyRegistered = true
    }

    private fun unregisterNoisy() {
        if (!noisyRegistered) return
        context.unregisterReceiver(noisyReceiver)
        noisyRegistered = false
    }

    // --- Wake lock ------------------------------------------------------------

    private fun acquireWakeLock() {
        val lock = wakeLock ?: (context.getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "pshhhhh:playback")
            .apply { setReferenceCounted(false) }
            .also { wakeLock = it }
        lock.acquire()
    }

    private fun releaseWakeLock() {
        wakeLock?.takeIf { it.isHeld }?.release()
    }

    // --- One loop on one AudioTrack -----------------------------------------

    /** Equal-power fade from 0 to 1 (or 1 to 0 when [out]). */
    private fun fade(ms: Long, out: Boolean): VolumeShaper.Configuration {
        val times = FloatArray(9) { it / 8f }
        val volumes = FloatArray(9) { (if (out) cos(times[it] * PI / 2) else sin(times[it] * PI / 2)).toFloat() }
        return VolumeShaper.Configuration.Builder()
            .setCurve(times, volumes)
            .setInterpolatorType(VolumeShaper.Configuration.INTERPOLATOR_TYPE_CUBIC)
            .setDuration(ms)
            .build()
    }

    private class Voice(
        private val left: ShortArray,
        private val right: ShortArray?,
        private val rate: Int,
        attributes: AudioAttributes,
    ) {
        private val channels = if (right == null) 1 else 2
        private val track: AudioTrack = AudioTrack.Builder()
            .setAudioAttributes(attributes)
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(rate)
                    .setChannelMask(if (right == null) AudioFormat.CHANNEL_OUT_MONO else AudioFormat.CHANNEL_OUT_STEREO)
                    .build()
            )
            .setTransferMode(AudioTrack.MODE_STREAM)
            .setPerformanceMode(AudioTrack.PERFORMANCE_MODE_POWER_SAVING)
            .setBufferSizeInBytes(rate * channels * 2) // about 1 s
            .build()

        @Volatile private var alive = true
        private var shaper: VolumeShaper? = null
        private var thread: Thread? = null

        /** Starts or resumes playing with a fade-in. */
        fun start(fadeMs: Long) {
            if (!alive) return
            track.play()
            val config = fade(fadeMs, out = false)
            val s = shaper
            if (s == null) {
                shaper = track.createVolumeShaper(config).also { it.apply(VolumeShaper.Operation.PLAY) }
            } else {
                s.replace(config, VolumeShaper.Operation.PLAY, true)
            }
            if (thread == null) thread = Thread(::feed, "noise-feed").apply { start() }
        }

        fun fadeOut(ms: Long) {
            shaper?.replace(fade(ms, out = true), VolumeShaper.Operation.PLAY, true)
        }

        fun fadeOutAndRelease(ms: Long) {
            fadeOut(ms)
            main.postDelayed({ release() }, ms + 50)
        }

        fun pauseTrack() {
            if (alive) track.pause()
        }

        /** Stops for good. The feeder thread releases the track when it exits. */
        fun release() {
            if (!alive) return
            alive = false
            try {
                track.pause()
                track.flush() // unblocks a blocking write
            } catch (_: IllegalStateException) {
            }
            if (thread == null) track.release()
        }

        private fun feed() {
            val frames = rate / 4
            val buf = ShortArray(frames * channels)
            var posL = 0
            var posR = 0
            try {
                while (alive) {
                    if (right == null) {
                        var i = 0
                        while (i < frames) {
                            val n = minOf(frames - i, left.size - posL)
                            System.arraycopy(left, posL, buf, i, n)
                            i += n
                            posL = (posL + n) % left.size
                        }
                    } else {
                        var i = 0
                        while (i < frames) {
                            buf[2 * i] = left[posL]
                            buf[2 * i + 1] = right[posR]
                            if (++posL == left.size) posL = 0
                            if (++posR == right.size) posR = 0
                            i++
                        }
                    }
                    var off = 0
                    while (off < buf.size && alive) {
                        val w = track.write(buf, off, buf.size - off, AudioTrack.WRITE_BLOCKING)
                        if (w < 0) {
                            alive = false
                            break
                        }
                        off += w
                    }
                }
            } finally {
                track.release()
            }
        }
    }
}
