package br.com.escalas.louvor_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import androidx.annotation.RequiresApi

/**
 * Toca o [Sequencer] num AudioTrack de baixa latência e cuida de foco de áudio
 * e interrupções, e a saída de áudio escolhida. Veio do pauta-metronomo.
 *
 * Android 8+ (`AudioFocusRequest`, `PERFORMANCE_MODE_LOW_LATENCY`): abaixo disso
 * o canal responde que não há metrônomo e o botão não aparece.
 */
@RequiresApi(Build.VERSION_CODES.O)
class MetronomeEngine(
    private val context: Context,
    private val onBeat: (Int, Int) -> Unit,
    private val onInterrupted: () -> Unit,
) {
    private val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val main = Handler(Looper.getMainLooper())

    // Taxa e bloco nativos do aparelho: condição para o caminho rápido (fast track) do Android.
    private val sampleRate =
        audioManager.getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)?.toIntOrNull() ?: 48000
    private val chunk =
        audioManager.getProperty(AudioManager.PROPERTY_OUTPUT_FRAMES_PER_BUFFER)?.toIntOrNull() ?: 256

    val sequencer = Sequencer(sampleRate)

    @Volatile private var running = false
    private var thread: Thread? = null

    /** Saída escolhida, pelo nome de [outputs]; null = a que o Android escolher. */
    @Volatile private var output: String? = null

    private fun label(d: AudioDeviceInfo): String? = when (d.type) {
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "Alto-falante do aparelho"
        AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "Saída de fone (P2)"
        AudioDeviceInfo.TYPE_USB_DEVICE, AudioDeviceInfo.TYPE_USB_HEADSET -> "USB · ${d.productName}"
        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP -> "Bluetooth · ${d.productName}"
        AudioDeviceInfo.TYPE_HDMI -> "HDMI"
        else -> null
    }

    private fun devices() = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)

    /** Saídas que dá para escolher agora. */
    fun outputs(): List<String> = devices().mapNotNull(::label).distinct()

    fun setOutput(name: String?) {
        if (output == name) return
        output = name
        // Tocando, reabre o áudio já na saída nova, sem voltar ao primeiro tempo.
        // Sem o foco de volta, a tela precisa saber que parou.
        if (running) {
            stop(reset = false)
            if (!play()) onInterrupted()
        }
    }

    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()

    // Perda de foco (ligação, outro player): para e avisa a tela. Não retoma sozinho:
    // um click voltando do nada no retorno dos músicos é pior que ficar parado.
    private val focusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
        .setAudioAttributes(attributes)
        .setOnAudioFocusChangeListener({ change ->
            if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) interrupt()
        }, main)
        .build()

    // Cabo desconectado: para, em vez de soar no alto-falante do aparelho.
    private val noisyReceiver = object : BroadcastReceiver() {
        override fun onReceive(c: Context?, i: Intent?) = interrupt()
    }

    // No Pauta o click sempre recomeça do primeiro tempo: o próximo toque pode
    // ser em outra música.
    private fun interrupt() {
        if (!running) return
        stop(reset = true)
        onInterrupted()
    }

    /** Devolve false se o Android negou o foco de áudio (ex.: ligação em andamento). */
    fun play(): Boolean {
        if (running) return true
        if (audioManager.requestAudioFocus(focusRequest) != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) return false
        context.registerReceiver(noisyReceiver, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
        sequencer.resume()
        running = true
        thread = Thread(::loop, "metronome-audio").also { it.start() }
        return true
    }

    fun stop(reset: Boolean) {
        if (running) {
            running = false
            thread?.join()
            thread = null
            context.unregisterReceiver(noisyReceiver)
            audioManager.abandonAudioFocusRequest(focusRequest)
            main.removeCallbacksAndMessages(null)
        }
        if (reset) sequencer.reset()
    }

    private fun loop() {
        Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
        var track: AudioTrack? = null
        try {
            val format = AudioFormat.Builder()
                .setSampleRate(sampleRate)
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                .build()
            val minBytes = AudioTrack.getMinBufferSize(
                sampleRate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT)
            val out = AudioTrack.Builder()
                .setAudioAttributes(attributes)
                .setAudioFormat(format)
                .setBufferSizeInBytes(maxOf(minBytes, chunk * 2 * 2))
                .setPerformanceMode(AudioTrack.PERFORMANCE_MODE_LOW_LATENCY)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
            track = out
            // Saída que não está mais conectada: fica a padrão do Android.
            devices().firstOrNull { output != null && label(it) == output }?.let(out::setPreferredDevice)
            // Atrasa o indicador visual pelo tempo que o áudio leva para sair do buffer.
            val latencyMs = out.bufferSizeInFrames * 1000L / sampleRate
            val buf = ShortArray(chunk)
            out.play()
            while (running) {
                sequencer.render(buf) { beat, count -> main.postDelayed({ onBeat(beat, count) }, latencyMs) }
                if (out.write(buf, 0, buf.size) < 0) break
            }
        } catch (e: Exception) {
            // O aparelho recusou o áudio (sem AudioTrack livre, saída sumiu): o
            // click para, sem derrubar o app. O `finally` avisa a tela.
        } finally {
            track?.run {
                runCatching { pause(); flush() }
                release()
            }
            // Saiu sem ninguém pedir `stop`: foi falha. Solta o foco e avisa a tela.
            if (running) main.post { interrupt() }
        }
    }
}
