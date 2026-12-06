/// Calcula o BPM a partir de toques sucessivos.
class TapTempo {
  final _taps = <DateTime>[];

  /// Registra um toque. Devolve o BPM (média dos últimos intervalos) ou null
  /// no primeiro toque de uma medição.
  int? tap([DateTime? now]) {
    now ??= DateTime.now();
    // Pausa longa: é uma medição nova, não um andamento lentíssimo.
    if (_taps.isNotEmpty && now.difference(_taps.last) > _timeout) {
      _taps.clear();
    }
    _taps.add(now);
    // Só os últimos toques: acompanha mudança de andamento sem oscilar a cada toque.
    if (_taps.length > _window) _taps.removeAt(0);
    final span = _taps.last.difference(_taps.first).inMicroseconds;
    if (span <= 0) return null;
    return (60e6 * (_taps.length - 1) / span).round();
  }

  static const _timeout = Duration(seconds: 2);
  static const _window = 6;
}
