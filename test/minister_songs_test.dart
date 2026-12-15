import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/features/events/domain/event_models.dart';

/// Quem ministra monta as músicas da escala publicada; a anotação de cada um
/// chega com a música.
void main() {
  Event escala({String status = 'PUBLISHED', String? ministro}) =>
      Event.fromJson({
        'id': 'e1',
        'teamId': 't1',
        'startsAt': '2026-08-16T12:00:00.000Z',
        'status': status,
        'timezone': 'America/Sao_Paulo',
        'services': [],
        'assignments': [],
        'songs': [
          {
            'songId': 's1',
            'serviceId': 'sv1',
            'title': 'Alfa e Ômega',
            'myNote': 'Ler o Salmo 23 antes',
          },
        ],
        if (ministro != null)
          'minister': {'membershipId': ministro, 'displayName': 'Josy'},
      });

  test('quem ministra a escala publicada monta as músicas', () {
    final publicada = escala(ministro: 'm1');
    expect(
      publicada.songsEditableBy(canManage: false, membershipId: 'm1'),
      isTrue,
    );
  });

  test('no rascunho, só a liderança', () {
    final rascunho = escala(status: 'DRAFT', ministro: 'm1');
    expect(
      rascunho.songsEditableBy(canManage: false, membershipId: 'm1'),
      isFalse,
    );
    expect(
      rascunho.songsEditableBy(canManage: true, membershipId: 'm9'),
      isTrue,
    );
  });

  test('quem não ministra não monta', () {
    final publicada = escala(ministro: 'm1');
    final semMinistro = escala();
    expect(
      publicada.songsEditableBy(canManage: false, membershipId: 'm2'),
      isFalse,
    );
    expect(
      semMinistro.songsEditableBy(canManage: false, membershipId: 'm2'),
      isFalse,
    );
  });

  test('a anotação de quem lê vem na música', () {
    expect(escala().songs.single.myNote, 'Ler o Salmo 23 antes');
  });
}
