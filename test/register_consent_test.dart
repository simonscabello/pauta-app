import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/features/auth/presentation/register_screen.dart';
import 'package:louvor_app/shared/widgets/app_submit_button.dart';

void main() {
  testWidgets('sem a caixa dos dados sensíveis, o cadastro não sai',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: RegisterScreen())),
    );

    await tester.enterText(find.widgetWithText(TextFormField, 'Seu nome'), 'Ana');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'seu@email.com'),
      'ana@teste.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Ao menos 8 caracteres'),
      'senhaLonga1',
    );
    await tester.ensureVisible(find.byType(AppSubmitButton));
    await tester.tap(find.byType(AppSubmitButton));
    await tester.pump();

    expect(find.text('Marque para criar a conta.'), findsOneWidget);

    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });
}
