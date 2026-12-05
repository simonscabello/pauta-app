import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/shared/widgets/app_avatar.dart';
import 'package:louvor_app/shared/widgets/brand_avatar.dart';

void main() {
  testWidgets('sem foto, mostra o desenho da pessoa no tamanho do avatar',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Center(child: AppAvatar(name: 'Samuel Silva', radius: 18)),
        ),
      ),
    );

    expect(find.byType(BrandAvatar), findsOneWidget);
    expect(tester.getSize(find.byType(BrandAvatar)), const Size(36, 36));
    expect(find.text('S'), findsNothing);
  });

  testWidgets('foto que não carrega deixa o desenho no lugar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: AppAvatar(
            name: 'Samuel Silva',
            imageUrl: '/uploads/avatars/inexistente.png',
          ),
        ),
      ),
    );

    // O teste nao faz rede (o HttpClient do flutter_test devolve 400), e e
    // justamente esse o caso que precisa continuar legivel: foto que nao
    // carrega nao pode deixar um circulo vazio na lista.
    await tester.pump();
    expect(find.byType(BrandAvatar), findsOneWidget);
  });

  test('o desenho é sempre o mesmo para o mesmo nome', () {
    expect(
      BrandAvatar.indexFor('  ana LIMA '),
      BrandAvatar.indexFor('Ana Lima'),
    );
    // A mesma conta da prévia aprovada (Python): outro cliente que desenhar o
    // avatar precisa chegar nestes números.
    expect(BrandAvatar.indexFor('Ana Lima'), 9);
    expect(BrandAvatar.indexFor('Bruno Costa'), 11);
    expect(BrandAvatar.indexFor('Gabriel Souza'), 0);
    expect(BrandAvatar.names[9], 'Rosto claro');
  });

  test('os 16 desenhos aparecem numa equipe grande', () {
    final used = {
      for (var i = 0; i < 300; i++) BrandAvatar.indexFor('Pessoa $i'),
    };
    expect(BrandAvatar.names, hasLength(16));
    expect(used, hasLength(16));
  });
}
