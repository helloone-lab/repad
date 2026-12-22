package local.repad.mobile

import android.os.Bundle
import android.view.WindowManager
import android.media.MediaPlayer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var player: MediaPlayer? = null
    private var foreground = false
    private val privacy by lazy { getSharedPreferences("window", MODE_PRIVATE) }
    private fun protect(enabled: Boolean) {
        if (enabled) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        protect(privacy.getBoolean("secure",true))
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "repad/window").setMethodCallHandler { call, result ->
            when (call.method) {
                "dpi" -> resources.displayMetrics.let { result.success(listOf(it.xdpi.toDouble()/it.density, it.ydpi.toDouble()/it.density)) }
                "get" -> result.success(privacy.getBoolean("secure",true))
                "set" -> {
                    val enabled = call.arguments as? Boolean ?: true
                    protect(enabled)
                    privacy.edit().putBoolean("secure",enabled).apply()
                    result.success(enabled)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "repad/purr").setMethodCallHandler { call, result ->
            try {
                if (call.method == "play" && foreground) {
                    if (player == null) player = MediaPlayer.create(this,R.raw.purr)
                    player?.apply {
                        isLooping = true
                        setVolume(0.35f,0.35f)
                        start()
                    }
                } else player?.pause()
                result.success(null)
            } catch (e: RuntimeException) {
                player?.release()
                player=null
                result.success(null)
            }
        }
    }
    override fun onResume() {
        super.onResume()
        foreground=true
    }
    override fun onPause() {
        foreground=false
        player?.release()
        player=null
        super.onPause()
    }
}
