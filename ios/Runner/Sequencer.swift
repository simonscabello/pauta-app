import Foundation

/// Gera o PCM do metrônomo, contado em amostras. É o `Sequencer.kt` do Android
/// em Swift: mudou o som ou a contagem lá, muda aqui (e no `pauta-web.js`).
final class Sequencer {
  struct Settings {
    var bpm = 120
    var beats = 4
    var subdivision = 1
    /// Estado de cada tempo: 0 normal, 1 acento, 2 mudo.
    var accents: [Int] = []
    /// Compassos de contagem antes do click, a cada início a partir do `reset`.
    var countIn = 0
    /// Timbre: 0 madeira, 1 digital, 2 cowbell, 3 clave.
    var voice = 0
    var mainVol: Float = 0.8
    var accentVol: Float = 1
  }

  private let sampleRate: Double
  /// Por timbre: acento, tempo normal, subdivisão.
  private let voices: [[[Float]]]

  // A tela grava e a thread de áudio lê. A de áudio nunca espera pela trava:
  // ocupada, toca mais um bloco com o ajuste anterior.
  private let lock = NSLock()
  private var pending = Settings()
  private var current = Settings()

  private var tick = 0
  private var untilNext = 0.0
  private var sound: [Float] = []
  private var pos = 0
  private var gain: Float = 0
  private var fresh = true
  private var countLeft = 0

  init(sampleRate: Double) {
    self.sampleRate = sampleRate

    func tone(_ ms: Double, _ decay: Double, _ wave: (Double) -> Double) -> [Float] {
      let n = Int(sampleRate * ms / 1000)
      return (0..<n).map { i in
        let t = Double(i) / sampleRate
        let attack = min(1.0, Double(i) / (sampleRate * 0.0005))  // 0,5 ms, evita estalo
        let release = min(1.0, Double(n - i) / (sampleRate * 0.002))  // idem no fim
        return Float(wave(t) * exp(-t / decay) * attack * release)
      }
    }
    func woodblock(_ freq: Double) -> [Float] {
      tone(60, 0.011) { t in
        (sin(2 * .pi * freq * t) + 0.45 * sin(2 * .pi * freq * 2.72 * t)) / 1.45
      }
    }
    func sine(_ freq: Double, _ decay: Double) -> [Float] {
      tone(50, decay) { t in sin(2 * .pi * freq * t) }
    }
    func square(_ freq: Double, _ t: Double) -> Double {
      let s = sin(2 * .pi * freq * t)
      return s > 0 ? 1 : (s < 0 ? -1 : 0)
    }
    func cowbell(_ pitch: Double) -> [Float] {
      tone(180, 0.045) { t in (square(540 * pitch, t) + square(800 * pitch, t)) * 0.3 }
    }

    voices = [
      [woodblock(1700), woodblock(1250), woodblock(900)],
      [sine(1760, 0.016), sine(1320, 0.016), sine(880, 0.016)],
      [cowbell(1), cowbell(0.8), cowbell(0.62)],
      [sine(2500, 0.007), sine(2000, 0.007), sine(1500, 0.007)],
    ]
  }

  func configure(_ settings: Settings) {
    lock.lock()
    pending = settings
    lock.unlock()
  }

  /// Volta ao primeiro tempo. Chamar só com o áudio parado.
  func reset() {
    tick = 0
    fresh = true
    resume()
  }

  /// O próximo click sai na primeira amostra. Chamar só com o áudio parado.
  func resume() {
    untilNext = 0
    pos = sound.count
  }

  /// Preenche `out`. A cada tempo iniciado chama `onBeat` com o índice do tempo
  /// (0 = primeiro) e quantos tempos de contagem faltam, contando este.
  func render(_ out: UnsafeMutableBufferPointer<Float>, onBeat: (Int, Int) -> Void) {
    if lock.try() {
      current = pending
      lock.unlock()
    }
    let s = current
    for i in out.indices {
      if untilNext <= 0 {
        let subs = max(1, s.subdivision)
        if fresh {
          fresh = false
          countLeft = max(0, s.countIn) * s.beats
        }
        if tick >= s.beats * subs { tick = 0 }
        let beat = tick / subs
        let first = beat == 0 ? 1 : 0
        // Na contagem todo tempo soa, mesmo os configurados como mudos.
        let state = countLeft > 0 || beat >= s.accents.count ? first : s.accents[beat]
        let voice = voices[min(max(s.voice, 0), voices.count - 1)]
        if tick % subs != 0 {
          sound = voice[2]
          gain = state == 2 ? 0 : s.mainVol * 0.5
        } else {
          sound = voice[state == 1 ? 0 : 1]
          gain = state == 1 ? s.accentVol : (state == 2 ? 0 : s.mainVol)
          onBeat(beat, countLeft)
          if countLeft > 0 { countLeft -= 1 }
        }
        pos = 0
        tick += 1
        // Soma, em vez de atribuir, para o arredondamento não acumular.
        untilNext += sampleRate * 60 / Double(min(max(s.bpm, 20), 400) * subs)
      }
      if pos < sound.count {
        out[i] = sound[pos] * gain
        pos += 1
      } else {
        out[i] = 0
      }
      untilNext -= 1
    }
  }
}
