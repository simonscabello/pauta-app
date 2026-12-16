import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/theme/app_icons.dart';
import 'package:louvor_app/shared/widgets/app_fact_list.dart';

Widget _app(Widget child) => MaterialApp(
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(24), child: child),
      ),
    );

void main() {
  testWidgets('dois cultos e funções longas aparecem inteiros, sem estourar',
      (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: _app(
          const AppFactList(
            facts: [
              AppFact(
                icon: AppIcons.church,
                label: 'Cultos',
                value: 'Manhã 08:30\nNoite 19:00',
              ),
              AppFact(
                icon: AppIcons.clock,
                label: 'Ensaio',
                value: 'sáb 19:00',
              ),
              AppFact(
                icon: AppIcons.musicNotes,
                label: 'Funções',
                value: 'Ministra · Vocal · Violão',
                // Os selos no lugar do texto; o texto fica para o leitor de
                // tela.
                valueChild: Wrap(
                  children: [Text('Ministra'), Text('Vocal'), Text('Violão')],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Manhã 08:30'), findsOneWidget);
    expect(find.text('Noite 19:00'), findsOneWidget);
    expect(find.text('Violão'), findsOneWidget);
    expect(find.bySemanticsLabel('Ministra · Vocal · Violão'), findsOneWidget);
    expect(find.byIcon(AppIcons.clock), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('funções na linha de baixo: lado a lado, alinhadas à direita',
      (tester) async {
    tester.view.physicalSize = const Size(412, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Widget selo(String nome) =>
        SizedBox(width: 120, height: 32, child: Text(nome));

    await tester.pumpWidget(
      _app(
        AppFactList(
          facts: [
            AppFact(
              icon: AppIcons.musicNotes,
              label: 'Funções',
              value: 'Ministra · Vocal · Teclado',
              valueBelow: true,
              valueChild: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [selo('Ministra'), selo('Vocal'), selo('Teclado')],
              ),
            ),
          ],
        ),
      ),
    );

    final rotulo = tester.getRect(find.text('Funções'));
    final ministra = tester.getRect(find.text('Ministra'));
    final vocal = tester.getRect(find.text('Vocal'));
    final teclado = tester.getRect(find.text('Teclado'));
    // Embaixo do rótulo, e não espremidas ao lado dele.
    expect(ministra.top, greaterThan(rotulo.bottom));
    // Duas cabem lado a lado; a terceira desce, encostada à direita.
    expect(vocal.top, ministra.top);
    expect(teclado.top, greaterThan(vocal.bottom));
    expect(teclado.right, vocal.right);
    expect(find.bySemanticsLabel('Ministra · Vocal · Teclado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
