import AVFoundation
import Flutter

/// O click no iPhone: o canal `pauta/metronome` (`lib/core/metronome/`), com o
/// mesmo contrato da `MainActivity.kt`. A saída de áudio é a que o iOS escolher,
/// por isso `outputs` responde vazio e a linha não aparece na tela.
final class MetronomeEngine {
  private static let sampleRate = 48000.0

  private let channel: FlutterMethodChannel
  private let sequencer = Sequencer(sampleRate: MetronomeEngine.sampleRate)
  private var engine: AVAudioEngine?
  private var observers: [NSObjectProtocol] = []
  /// Muda a cada parada: o tempo agendado antes dela não chega à tela depois.
  private var session = 0
  /// Do cálculo à saída do som. Lido na thread principal: consultar a sessão
  /// de áudio dentro do `render` pode atrasar o buffer.
  private var latency = 0.0

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "pauta/metronome", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(FlutterMethodNotImplemented) }
      self.handle(call, result)
    }

    let center = NotificationCenter.default
    // Ligação, Siri, outro player: para e não volta sozinho.
    observers.append(
      center.addObserver(
        forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
      ) { [weak self] note in
        let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        if type == AVAudioSession.InterruptionType.began.rawValue { self?.interrupt() }
      })
    // Fone desconectado: para, em vez de soar no alto-falante.
    observers.append(
      center.addObserver(
        forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
      ) { [weak self] note in
        self?.updateLatency()
        let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
        if reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
          self?.interrupt()
        }
      })
    // Saída nova com outra taxa: o iOS para o motor sozinho. Segue do mesmo
    // tempo ou, se não der, avisa a tela.
    observers.append(
      center.addObserver(
        forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main
      ) { [weak self] note in
        guard let self, let engine = self.engine, note.object as? AVAudioEngine === engine,
          !engine.isRunning
        else { return }
        do { try engine.start() } catch { self.interrupt() }
      })
  }

  deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }

  private func handle(_ call: FlutterMethodCall, _ result: FlutterResult) {
    switch call.method {
    case "supported": result(true)
    case "set":
      guard let settings = Self.settings(call.arguments) else {
        return result(FlutterError(code: "bad-args", message: nil, details: nil))
      }
      sequencer.configure(settings)
      result(nil)
    case "play": result(play())
    case "pause":
      stop(reset: false)
      result(nil)
    case "stop":
      stop(reset: true)
      result(nil)
    case "outputs": result([String]())
    case "setOutput": result(nil)
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func updateLatency() {
    let audio = AVAudioSession.sharedInstance()
    latency = audio.outputLatency + audio.ioBufferDuration
  }

  private static func settings(_ arguments: Any?) -> Sequencer.Settings? {
    guard let args = arguments as? [String: Any],
      let bpm = args["bpm"] as? Int,
      let beats = args["beats"] as? Int, beats > 0,
      let subdivision = args["subdivision"] as? Int,
      let accents = args["accents"] as? [Int],
      let countIn = args["countIn"] as? Int,
      let voice = args["sound"] as? Int,
      let mainVol = args["mainVol"] as? Double,
      let accentVol = args["accentVol"] as? Double
    else { return nil }
    return Sequencer.Settings(
      bpm: bpm, beats: beats, subdivision: subdivision, accents: accents, countIn: countIn,
      voice: voice, mainVol: Float(mainVol), accentVol: Float(accentVol))
  }

  /// Devolve false se o iPhone negou o som (ex.: ligação em andamento).
  private func play() -> Bool {
    if engine != nil { return true }
    let audio = AVAudioSession.sharedInstance()
    guard
      let format = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1)
    else { return false }
    do {
      // `.playback` soa mesmo com a chave de silencioso ligada.
      try audio.setCategory(.playback)
      try audio.setPreferredIOBufferDuration(0.01)
      try audio.setActive(true)

      let engine = AVAudioEngine()
      let id = session
      let source = AVAudioSourceNode(format: format) { [weak self, sequencer] _, _, _, buffers in
        let list = UnsafeMutableAudioBufferListPointer(buffers)
        guard let first = list.first else { return noErr }
        sequencer.render(UnsafeMutableBufferPointer<Float>(first)) { beat, count in
          // A tela acende quando o som sai do aparelho, e não quando é calculado.
          let rendered = DispatchTime.now()
          DispatchQueue.main.async {
            guard let self else { return }
            DispatchQueue.main.asyncAfter(deadline: rendered + self.latency) {
              guard self.session == id else { return }
              self.channel.invokeMethod("beat", arguments: [beat, count])
            }
          }
        }
        return noErr
      }
      engine.attach(source)
      engine.connect(source, to: engine.mainMixerNode, format: format)
      sequencer.resume()
      try engine.start()
      self.engine = engine
      updateLatency()
      return true
    } catch {
      try? audio.setActive(false, options: .notifyOthersOnDeactivation)
      return false
    }
  }

  private func stop(reset: Bool) {
    if let engine {
      session += 1
      engine.stop()
      self.engine = nil
      try? AVAudioSession.sharedInstance().setActive(
        false, options: .notifyOthersOnDeactivation)
    }
    if reset { sequencer.reset() }
  }

  private func interrupt() {
    guard engine != nil else { return }
    stop(reset: true)
    channel.invokeMethod("interrupted", arguments: nil)
  }
}
