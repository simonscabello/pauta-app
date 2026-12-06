package br.com.escalas.louvor_app

import android.os.Build
import android.os.Bundle
import android.window.SplashScreenView
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.renderer.FlutterUiDisplayListener
import io.flutter.plugin.common.MethodChannel

/**
 * A abertura do sistema (Android 12+) sai de uma vez, quando a do Flutter já
 * desenha a mesma nota no mesmo lugar, e só então o Flutter começa a animar
 * (`SplashFrame`, canal `pauta/abertura`).
 *
 * Sem isto o sistema tirava a abertura dele esmaecendo, ~0,3 s depois do
 * primeiro quadro do Flutter: a nota, que já voava por baixo, aparecia no meio
 * da volta, de cabeça para baixo.
 */
class MainActivity : FlutterFragmentActivity() {
    private var systemSplashGone = Build.VERSION.SDK_INT < Build.VERSION_CODES.S
    private var waiting: MethodChannel.Result? = null
    private var engine: FlutterEngine? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { view -> dismissWhenFlutterIsShowing(view) }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        engine = flutterEngine
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pauta/abertura")
            .setMethodCallHandler { call, result ->
                when {
                    call.method != "aguardarAberturaDoSistema" -> result.notImplemented()
                    systemSplashGone -> result.success(null)
                    else -> waiting = result
                }
            }
        configureMetronome(flutterEngine)
    }

    /** O click do leitor (`lib/core/metronome/`). Sem motor abaixo do Android 8. */
    private fun configureMetronome(flutterEngine: FlutterEngine) {
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pauta/metronome")
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            channel.setMethodCallHandler { call, result ->
                if (call.method == "supported") result.success(false) else result.notImplemented()
            }
            return
        }
        val engine = MetronomeEngine(
            applicationContext,
            onBeat = { beat, count -> channel.invokeMethod("beat", listOf(beat, count)) },
            onInterrupted = { channel.invokeMethod("interrupted", null) },
        )
        metronome = engine
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "supported" -> result.success(true)
                "set" -> {
                    engine.sequencer.apply {
                        bpm = call.argument<Int>("bpm")!!
                        beats = call.argument<Int>("beats")!!
                        subdivision = call.argument<Int>("subdivision")!!
                        accents = call.argument<List<Int>>("accents")!!.toIntArray()
                        countIn = call.argument<Int>("countIn")!!
                        voice = call.argument<Int>("sound")!!
                        mainVol = call.argument<Double>("mainVol")!!.toFloat()
                        accentVol = call.argument<Double>("accentVol")!!.toFloat()
                    }
                    result.success(null)
                }
                "play" -> result.success(engine.play())
                "pause" -> { engine.stop(reset = false); result.success(null) }
                "stop" -> { engine.stop(reset = true); result.success(null) }
                "outputs" -> result.success(engine.outputs())
                "setOutput" -> { engine.setOutput(call.arguments as String?); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }

    private var metronome: MetronomeEngine? = null

    override fun onDestroy() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) metronome?.stop(reset = true)
        super.onDestroy()
    }

    // Tirar antes de o Flutter desenhar mostraria o fundo cobalto sem a nota.
    @RequiresApi(Build.VERSION_CODES.S)
    private fun dismissWhenFlutterIsShowing(view: SplashScreenView) {
        val renderer = engine?.renderer
        if (renderer == null || renderer.isDisplayingFlutterUi) {
            dismissSystemSplash(view)
            return
        }
        renderer.addIsDisplayingFlutterUiListener(object : FlutterUiDisplayListener {
            override fun onFlutterUiDisplayed() {
                renderer.removeIsDisplayingFlutterUiListener(this)
                dismissSystemSplash(view)
            }

            override fun onFlutterUiNoLongerDisplayed() {}
        })
    }

    @RequiresApi(Build.VERSION_CODES.S)
    private fun dismissSystemSplash(view: SplashScreenView) {
        view.remove()
        systemSplashGone = true
        waiting?.success(null)
        waiting = null
    }
}
