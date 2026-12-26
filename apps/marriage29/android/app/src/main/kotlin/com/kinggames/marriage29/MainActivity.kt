package com.kinggames.marriage29

import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ConcurrentHashMap

/** Hosts the Flutter UI and a tiny SoundPool bridge ("king/sfx") that plays the short game sounds. */
class MainActivity : FlutterActivity() {
    private var pool: SoundPool? = null
    private val ids = ConcurrentHashMap<String, Int>()
    private val ready = ConcurrentHashMap.newKeySet<Int>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val sp = SoundPool.Builder().setMaxStreams(8).setAudioAttributes(attrs).build()
        sp.setOnLoadCompleteListener { _, id, status -> if (status == 0) ready.add(id) }
        pool = sp

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "king/sfx").setMethodCallHandler { call, result ->
            when (call.method) {
                "load" -> {
                    val name = call.argument<String>("name")
                    val bytes = call.argument<ByteArray>("bytes")
                    if (name == null || bytes == null) {
                        result.error("bad_args", "name and bytes are required", null)
                    } else {
                        val f = File(cacheDir, "sfx_$name.wav")
                        f.writeBytes(bytes)
                        ids[name] = sp.load(f.absolutePath, 1)
                        result.success(null)
                    }
                }
                "play" -> {
                    val id = ids[call.argument<String>("name")]
                    val vol = (call.argument<Double>("volume") ?: 1.0).toFloat()
                    if (id != null && ready.contains(id)) sp.play(id, vol, vol, 1, 0, 1f)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        pool?.release()
        pool = null
        super.onDestroy()
    }
}
