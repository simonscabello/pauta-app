import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/core/storage/read_cache.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/theme_mode_controller.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/application/biometric_service.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';
import 'package:louvor_app/features/auth/domain/biometric_texts.dart';
import 'package:louvor_app/features/profile/presentation/profile_screen.dart';
import 'package:louvor_app/features/whatsapp/data/whatsapp_repository.dart';
import 'package:louvor_app/features/whatsapp/domain/whatsapp_link.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('mostra nome, e-mail e botao sair', (tester) async {
    await _pumpPerfil(tester);

    expect(find.text('Samuel'), findsWidgets);
    expect(find.text('samuel@teste.com'), findsOneWidget);
    expect(find.text('Meus dados'), findsOneWidget);
    expect(find.text('Alterar senha'), findsOneWidget);

    // O seletor de tema empurrou "Sair" para fora da viewport padrao do
    // teste; ListView so monta o que esta visivel.
    await tester.scrollUntilVisible(
      find.text('Sair da conta'),
      200,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('Sair da conta'), findsOneWidget);
  });

  testWidgets('os assistentes de IA ficam em Segurança, depois da senha',
      (tester) async {
    await _pumpPerfil(tester);

    expect(find.text('Assistentes de IA'), findsOneWidget);
    expect(find.text('Claude e outros, só para consulta'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Alterar senha')).dy,
      lessThan(tester.getTopLeft(find.text('Assistentes de IA')).dy),
    );
  });

  testWidgets('a Ajuda fica no Perfil, junto do diagnóstico', (tester) async {
    await _pumpPerfil(tester);

    await tester.scrollUntilVisible(
      find.text('Ajuda'),
      200,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('Ajuda'), findsOneWidget);
    expect(
      find.text('Conhecer o Pauta e perguntas frequentes'),
      findsOneWidget,
    );
  });

  testWidgets('mostra quantas escalas e músicas estão disponíveis sem internet',
      (tester) async {
    await _pumpPerfil(
      tester,
      seedCache: (cache) async {
        await cache.saveEvent('e1', {
          'id': 'e1',
          'teamId': 't1',
          'startsAt': '2026-12-06T12:00:00Z',
          'status': 'PUBLISHED',
          'timezone': 'America/Sao_Paulo',
          'assignments': [],
          'songs': [],
        });
        await cache.saveEvent('e2', {
          'id': 'e2',
          'teamId': 't1',
          'startsAt': '2026-12-13T12:00:00Z',
          'status': 'PUBLISHED',
          'timezone': 'America/Sao_Paulo',
          'assignments': [],
          'songs': [],
        });
        await cache.saveSong('s1', {'id': 's1', 'title': 'M1'});
        await cache.saveSong('s2', {'id': 's2', 'title': 'M2'});
        await cache.saveSong('s3', {'id': 's3', 'title': 'M3'});
      },
    );

    await tester.scrollUntilVisible(
      find.text('Disponível sem internet'),
      200,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('Disponível sem internet'), findsOneWidget);
    expect(find.text('2 escalas, 3 músicas'), findsOneWidget);
  });

  testWidgets('ligar a biometria com o celular bloqueado por tentativas diz isso',
      (tester) async {
    await _pumpPerfil(
      tester,
      biometricResult: BiometricConfirmation.lockedOut,
    );

    await tester.tap(find.text(BiometricTexts.profileTitle));
    await tester.pump();
    await tester.pump();

    expect(find.text(BiometricTexts.profileLockedOut), findsOneWidget);
    expect(find.text(BiometricTexts.profileNotConfirmed), findsNothing);
  });

  testWidgets('digital não confirmada no Perfil mantém a frase de antes',
      (tester) async {
    await _pumpPerfil(
      tester,
      biometricResult: BiometricConfirmation.notConfirmed,
    );

    await tester.tap(find.text(BiometricTexts.profileTitle));
    await tester.pump();
    await tester.pump();

    expect(find.text(BiometricTexts.profileNotConfirmed), findsOneWidget);
  });

  /// O seletor Claro/Escuro/Sistema era um `SegmentedButton`, e num celular
  /// estreito ele quebrava o rótulo em duas linhas dentro do segmento. O que
  /// se protege agora é o contrário disso: as três opções continuam inteiras e
  /// à vista, sem estouro, na faixa de largura em que o app de fato é usado --
  /// e com a fonte do sistema aumentada, que é o segundo eixo do problema.
  group('o seletor de tema em telas estreitas', () {
    for (final width in [320.0, 360.0, 375.0, 414.0, 768.0]) {
      for (final scale in [1.0, 1.3, 1.6]) {
        testWidgets('cabe em ${width.toInt()}px a ${scale}x', (tester) async {
          // Viewport alta de propósito: o que está sob teste é a **largura**,
          // e com a lista virtualizada o cartão de tema sairia de cena por
          // falta de altura, não por falta de espaço lateral.
          await _pumpPerfil(
            tester,
            size: Size(width, 2400),
            textScale: scale,
          );

          expect(tester.takeException(), isNull);
          // Nenhuma das três pode sumir: "Sistema" é o padrão, e é a mais
          // comprida -- é ela que rolava para fora quando a barra rolava.
          for (final rotulo in ['Claro', 'Escuro', 'Sistema']) {
            expect(find.text(rotulo), findsOneWidget, reason: rotulo);
          }
        });
      }
    }

    testWidgets('tocar numa opção troca o tema do aparelho', (tester) async {
      await _pumpPerfil(tester, size: const Size(360, 2400));

      await tester.tap(find.text('Escuro'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProfileScreen)),
      );
      expect(container.read(themeModeProvider), ThemeMode.dark);
    });
  });
}

Future<void> _pumpPerfil(
  WidgetTester tester, {
  Size size = const Size(800, 1200),
  double textScale = 1.0,
  BiometricConfirmation? biometricResult,
  Future<void> Function(ReadCache cache)? seedCache,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  // O seletor de tema do perfil le a preferencia do aparelho.
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();
  if (seedCache != null) {
    await seedCache(ReadCache(prefs));
  }

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        whatsAppLinkProvider.overrideWith((ref) async => WhatsAppLink.off),
        if (biometricResult != null)
          biometricsAvailableProvider.overrideWith((ref) async => true),
        authControllerProvider.overrideWith(
          (ref) => FakeAuthController(
            ref,
            biometricResult: biometricResult,
            AuthState.signedIn(
              const AuthUser(
                id: '1',
                name: 'Samuel',
                email: 'samuel@teste.com',
                mustChangePassword: false,
              ),
              const [
                TeamSummary(
                  membershipId: 'm1',
                  teamId: 't1',
                  name: 'Ministerio de Louvor',
                  role: 'OWNER',
                  displayName: 'Samuel',
                ),
              ],
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const ProfileScreen(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class FakeAuthController extends AuthController {
  FakeAuthController(super.ref, this._initial, {this.biometricResult});

  final AuthState _initial;
  final BiometricConfirmation? biometricResult;

  @override
  Future<bool> get biometricsAvailable async => biometricResult != null;

  @override
  Future<bool> get biometricsEnabled async => false;

  @override
  Future<BiometricConfirmation> enableBiometrics() async => biometricResult!;

  @override
  Future<void> bootstrap() async {
    state = _initial;
  }
}
