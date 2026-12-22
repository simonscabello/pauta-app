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

  testWidgets('rótulo longo com a fonte a 1,6x quebra e não estoura',
      (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 800),
          textScaler: TextScaler.linear(1.6),
        ),
        child: _app(
          const AppFactList(
            facts: [
              AppFact(
                icon: AppIcons.musicNotes,
                label: 'Tom nesta escala',
                value: 'C#m7',
              ),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.text('C#m7')).width, greaterThan(40));
  });

  Future<void> funcoes(WidgetTester tester, double largura) async {
    tester.view.physicalSize = Size(largura, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Widget selo(String nome) =>
        SizedBox(width: 80, height: 32, child: Text(nome));

    await tester.pumpWidget(
      _app(
        AppFactList(
          facts: [
            AppFact(
              icon: AppIcons.musicNotes,
              label: 'Funções',
              value: 'Ministra · Vocal · Teclado',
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
  }

  testWidgets('funções com espaço: todas ao lado do rótulo, numa linha',
      (tester) async {
    await funcoes(tester, 800);

    final rotulo = tester.getRect(find.text('Funções'));
    final ministra = tester.getRect(find.text('Ministra'));
    final teclado = tester.getRect(find.text('Teclado'));
    expect(ministra.left, greaterThan(rotulo.right));
    expect(teclado.top, ministra.top);
    expect(find.bySemanticsLabel('Ministra · Vocal · Teclado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('funções sem espaço: lado a lado, e a que não cabe desce à direita',
      (tester) async {
    await funcoes(tester, 412);

    final rotulo = tester.getRect(find.text('Funções'));
    final ministra = tester.getRect(find.text('Ministra'));
    final vocal = tester.getRect(find.text('Vocal'));
    final teclado = tester.getRect(find.text('Teclado'));
    // Ao lado do rótulo, com a largura que ele deixa (e não só 3/5 dela).
    expect(ministra.left, greaterThan(rotulo.right));
    expect(vocal.top, ministra.top);
    expect(teclado.top, greaterThan(vocal.bottom));
    expect(teclado.right, vocal.right);
    expect(tester.takeException(), isNull);
  });
}
