package br.com.escalas.louvor_app

import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sign
import kotlin.math.sin

/**
 * Gera o PCM do metrônomo. O tempo é contado em amostras, então a precisão
 * depende só do relógio da placa de som, nunca de timers.
 * Sem dependências do Android para poder ser testado na JVM.
 */
class Sequencer(private val sampleRate: Int) {
    @Volatile var bpm = 120
    @Volatile var beats = 4
    @Volatile var subdivision = 1
    @Volatile var mainVol = 0.8f
    @Volatile var accentVol = 1f

    /** Estado de cada tempo: 0 normal, 1 acento, 2 mudo. Sem entrada para o tempo: acento só no primeiro. */
    @Volatile var accents = IntArray(0)

    /** Compassos de contagem antes do click, a cada início a partir do [reset]. */
    @Volatile var countIn = 0

    /** Timbre: 0 madeira, 1 digital, 2 cowbell, 3 clave. */
    @Volatile var voice = 0

    // Por timbre: acento, tempo normal, subdivisão.
    private val voices = arrayOf(
        arrayOf(woodblock(1700.0), woodblock(1250.0), woodblock(900.0)),
        arrayOf(sine(1760.0, 0.016), sine(1320.0, 0.016), sine(880.0, 0.016)),
        arrayOf(cowbell(1.0), cowbell(0.8), cowbell(0.62)),
        arrayOf(sine(2500.0, 0.007), sine(2000.0, 0.007), sine(1500.0, 0.007)),
    )

    private var tick = 0
    private var untilNext = 0.0
    private var sound = voices[0][1]
    private var pos = sound.size
    private var gain = 0f
    private var fresh = true
    private var countLeft = 0

    /** Volta ao primeiro tempo. Chamar só com a thread de áudio parada. */
    fun reset() {
        tick = 0
        fresh = true
        resume()
    }

    /** O próximo click sai na primeira amostra. Chamar só com a thread de áudio parada. */
    fun resume() {
        untilNext = 0.0
        pos = sound.size
    }

    /**
     * Preenche [buf]. A cada tempo iniciado chama [onBeat] com o índice do tempo
     * (0 = primeiro) e quantos tempos de contagem faltam, contando este (0 = click normal).
     * A contagem é só mais compassos na mesma linha de amostras: o click entra sem emenda.
     */
    fun render(buf: ShortArray, onBeat: (Int, Int) -> Unit) {
        for (i in buf.indices) {
            if (untilNext <= 0.0) {
                val subs = subdivision.coerceAtLeast(1)
                if (fresh) { fresh = false; countLeft = countIn.coerceAtLeast(0) * beats }
                if (tick >= beats * subs) tick = 0
                val beat = tick / subs
                val first = if (beat == 0) 1 else 0
                // Na contagem todo tempo soa, mesmo os configurados como mudos.
                val state = if (countLeft > 0) first else accents.getOrElse(beat) { first }
                val v = voices[voice.coerceIn(voices.indices)]
                if (tick % subs != 0) {
                    sound = v[2]; gain = if (state == 2) 0f else mainVol * 0.5f
                } else {
                    when (state) {
                        1 -> { sound = v[0]; gain = accentVol }
                        2 -> { sound = v[1]; gain = 0f }
                        else -> { sound = v[1]; gain = mainVol }
                    }
                    onBeat(beat, countLeft)
                    if (countLeft > 0) countLeft--
                }
                pos = 0
                tick++
                // soma (em vez de atribuir) para o erro de arredondamento não acumular
                untilNext += sampleRate * 60.0 / (bpm.coerceIn(20, 400) * subs)
            }
            buf[i] = if (pos < sound.size) (sound[pos++] * gain * Short.MAX_VALUE).toInt().toShort() else 0
            untilNext -= 1.0
        }
    }

    private fun tone(ms: Int, decay: Double, wave: (Double) -> Double): FloatArray {
        val n = sampleRate * ms / 1000
        return FloatArray(n) { i ->
            val t = i.toDouble() / sampleRate
            val attack = minOf(1.0, i / (sampleRate * 0.0005)) // 0,5 ms, evita estalo
            val release = minOf(1.0, (n - i) / (sampleRate * 0.002)) // idem no fim
            (wave(t) * exp(-t / decay) * attack * release).toFloat()
        }
    }

    // Bloco de madeira: fundamental + parcial inarmônico com decaimento rápido.
    private fun woodblock(freq: Double) = tone(60, 0.011) { t ->
        (sin(2 * PI * freq * t) + 0.45 * sin(2 * PI * freq * 2.72 * t)) / 1.45
    }

    // Senoide pura: bip digital (decaimento médio) ou clave (curto e agudo).
    private fun sine(freq: Double, decay: Double) = tone(50, decay) { t -> sin(2 * PI * freq * t) }

    // Cowbell: duas ondas quadradas desafinadas, como nas baterias eletrônicas.
    private fun cowbell(pitch: Double) = tone(180, 0.045) { t ->
        (sign(sin(2 * PI * 540 * pitch * t)) + sign(sin(2 * PI * 800 * pitch * t))) * 0.3
    }
}
