import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/router/page_title.dart';
import 'package:louvor_app/core/storage/shared_preferences_provider.dart';
import 'package:louvor_app/core/theme/app_theme.dart';
import 'package:louvor_app/features/auth/application/auth_controller.dart';
import 'package:louvor_app/features/auth/domain/auth_models.dart';
import 'package:louvor_app/features/profile/presentation/profile_screen.dart';
import 'package:louvor_app/features/whatsapp/data/whatsapp_repository.dart';
import 'package:louvor_app/features/whatsapp/domain/whatsapp_link.dart';
import 'package:louvor_app/features/whatsapp/presentation/whatsapp_settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('modelo e título', () {
    test('fromJson lê os estados da API', () {
      final off = WhatsAppLink.fromJson({
        'available': false,
        'linked': null,
        'linkCode': null,
      });
      expect(off.available, isFalse);
      expect(off.linked, isNull);
      expect(off.linkCode, isNull);
      expect(off.isLinked, isFalse);

      final pending = WhatsAppLink.fromJson({
        'available': true,
        'linked': null,
        'linkCode': {
          'code': 'PAUTA-7K2M9QXR',
          'expiresAt': '2026-12-02T15:30:00.000Z',
          'url': 'https://wa.me/5527993098601?text=PAUTA-7K2M9QXR',
        },
      });
      expect(pending.available, isTrue);
      expect(pending.linked, isNull);
      expect(pending.linkCode, isNotNull);
      expect(pending.linkCode!.code, 'PAUTA-7K2M9QXR');
      expect(
        pending.linkCode!.url,
        'https://wa.me/5527993098601?text=PAUTA-7K2M9QXR',
      );
      expect(
        pending.linkCode!.expiresAt.toUtc(),
        DateTime.utc(2026, 12, 2, 15, 30),
      );
      expect(
        pending.hasPendingCode(DateTime.utc(2026, 12, 2, 15, 10).toLocal()),
        isTrue,
      );
      expect(
        pending.hasPendingCode(DateTime.utc(2026, 12, 2, 15, 30).toLocal()),
        isFalse,
      );

      final linked = WhatsAppLink.fromJson({
        'available': true,
        'linked': {
          'phone': '5527998217807',
          'linkedAt': '2026-12-02T14:00:00.000Z',
        },
        'linkCode': null,
      });
      expect(linked.available, isTrue);
      expect(linked.isLinked, isTrue);
      expect(linked.linked!.phone, '5527998217807');
      expect(linked.linked!.formattedPhone, '+55 27 99821-7807');
      expect(
        linked.linked!.linkedAt!.toUtc(),
        DateTime.utc(2026, 12, 2, 14),
      );
    });

    test('formata telefone brasileiro e preserva outro formato com +', () {
      expect(formatWhatsAppNumber('5527998217807'), '+55 27 99821-7807');
      expect(formatWhatsAppNumber('552733334444'), '+55 27 3333-4444');
      expect(formatWhatsAppNumber('351912345678'), '+351912345678');
    });

    test('título da aba da rota /perfil/whatsapp', () {
      expect(
        pageTitleFor('/perfil/whatsapp'),
        'Avisos pelo WhatsApp · Pauta',
      );
    });
  });

  group('linha no Perfil', () {
    testWidgets('some quando available é false', (tester) async {
      await _pumpProfile(tester, _FakeRepository(WhatsAppLink.off));

      expect(find.text('Avisos pelo WhatsApp'), findsNothing);
    });

    testWidgets('aparece com "Desligado" quando available é true e sem vínculo',
        (tester) async {
      await _pumpProfile(
        tester,
        _FakeRepository(const WhatsAppLink(available: true)),
      );

      expect(find.text('Avisos pelo WhatsApp'), findsOneWidget);
      expect(find.text('Desligado'), findsOneWidget);
    });

    testWidgets('aparece com "Ligado" quando há número vinculado',
        (tester) async {
      await _pumpProfile(
        tester,
        _FakeRepository(
          WhatsAppLink(available: true, linked: _linkedPhone),
        ),
      );

      expect(find.text('Avisos pelo WhatsApp'), findsOneWidget);
      expect(find.text('Ligado'), findsOneWidget);
    });
  });

  group('tela de avisos pelo WhatsApp', () {
    testWidgets('sem available mostra indisponível e não oferece Ativar',
        (tester) async {
      await _pumpSettings(tester, _FakeRepository(WhatsAppLink.off));

      expect(find.text('Avisos pelo WhatsApp indisponíveis'), findsOneWidget);
      expect(find.text('Ativar'), findsNothing);
    });

    testWidgets(
        'desligado mostra Ativar, abre a URL e atualiza sozinho ao vincular',
        (tester) async {
      final repo = _FakeRepository(const WhatsAppLink(available: true));
      final openedUris = <Uri>[];
      await _pumpSettings(
        tester,
        repo,
        now: () => _baseNow,
        onLaunch: (uri) async {
          openedUris.add(uri);
          return true;
        },
      );

      expect(
        find.text(
          'Na segunda da semana de cada escala sua, o pedido de '
          'confirmação, com Confirmo direto no WhatsApp; na véspera, um '
          'lembrete. Imprevisto se avisa pela escala, no app.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Para parar, desligue aqui ou responda SAIR no WhatsApp.'),
        findsOneWidget,
      );
      expect(find.text('Ativar'), findsOneWidget);

      await tester.tap(find.text('Ativar'));
      await tester.pumpAndSettle();

      expect(repo.createCodeCalls, 1);
      expect(openedUris, [Uri.parse(_pendingCode.url)]);
      expect(find.text('Aguardando confirmação no WhatsApp'), findsOneWidget);
      expect(find.text('Abrir WhatsApp'), findsOneWidget);

      // O servidor vincula o número; a consulta periódica de 4 s traz o estado.
      repo.state = WhatsAppLink(available: true, linked: _linkedPhone);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(find.text('+55 27 99821-7807'), findsOneWidget);
      expect(find.text('Desligar'), findsOneWidget);
      expect(find.text('Avisos pelo WhatsApp ativados.'), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('para o polling quando o código vence', (tester) async {
      var now = _baseNow;
      final repo = _FakeRepository(
        WhatsAppLink(available: true, linkCode: _pendingCode),
      );
      await _pumpSettings(tester, repo, now: () => now);

      expect(find.text('Aguardando confirmação no WhatsApp'), findsOneWidget);
      final callsBeforeExpiry = repo.statusCalls;

      // Avança o relógio além do vencimento e deixa o timer disparar.
      now = _pendingCode.expiresAt.add(const Duration(minutes: 1));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(find.text('Ativar'), findsOneWidget);
      expect(find.textContaining('código anterior venceu'), findsOneWidget);
      final callsAfterExpiry = repo.statusCalls;
      expect(callsAfterExpiry, callsBeforeExpiry);

      // Mais 8 segundos sem novas consultas.
      await tester.pump(const Duration(seconds: 8));
      expect(repo.statusCalls, callsAfterExpiry);

      await _unmount(tester);
    });

    testWidgets('vinculado mostra número formatado e confirma antes de desligar',
        (tester) async {
      final repo = _FakeRepository(
        WhatsAppLink(available: true, linked: _linkedPhone),
      );
      await _pumpSettings(tester, repo);

      expect(find.text('+55 27 99821-7807'), findsOneWidget);
      expect(find.text('Ligado'), findsOneWidget);
      expect(find.text('Desligar'), findsOneWidget);
      expect(find.text('Ativar'), findsNothing);

      // Cancelar mantém ligado.
      await tester.tap(find.text('Desligar'));
      await tester.pumpAndSettle();
      expect(find.text('Desligar avisos pelo WhatsApp?'), findsOneWidget);
      expect(find.text('Manter ligado'), findsOneWidget);

      await tester.tap(find.text('Manter ligado'));
      await tester.pumpAndSettle();
      expect(repo.unlinked, isFalse);
      expect(find.text('+55 27 99821-7807'), findsOneWidget);

      // Confirmar desliga e volta para Ativar.
      await tester.tap(find.text('Desligar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Desligar'));
      await tester.pumpAndSettle();

      expect(repo.unlinked, isTrue);
      expect(find.text('Avisos pelo WhatsApp desligados.'), findsOneWidget);
      expect(find.text('Ativar'), findsOneWidget);
      expect(find.text('+55 27 99821-7807'), findsNothing);
    });

    testWidgets('cabe em 320px com fonte grande nos três estados',
        (tester) async {
      for (final state in [
        const WhatsAppLink(available: true),
        WhatsAppLink(available: true, linkCode: _pendingCode),
        WhatsAppLink(available: true, linked: _linkedPhone),
      ]) {
        await _pumpSettings(
          tester,
          _FakeRepository(state),
          now: () => _baseNow,
          size: const Size(320, 1600),
          textScale: 1.6,
        );
        expect(tester.takeException(), isNull);
        await _unmount(tester);
      }
    });
  });
}

final _baseNow = DateTime(2026, 12, 2, 12, 0);

final _linkedPhone = WhatsAppLinkedPhone(
  phone: '5527998217807',
  linkedAt: DateTime(2026, 12, 2, 11, 30),
);

final _pendingCode = WhatsAppLinkCode(
  code: 'PAUTA-7K2M9QXR',
  expiresAt: DateTime(2026, 12, 2, 12, 30),
  url: 'https://wa.me/5527993098601?text=PAUTA-7K2M9QXR',
);

class _FakeRepository extends WhatsAppRepository {
  _FakeRepository(this.state) : super(Dio());

  WhatsAppLink state;
  int statusCalls = 0;
  int createCodeCalls = 0;
  bool unlinked = false;

  @override
  Future<WhatsAppLink> status() async {
    statusCalls++;
    return state;
  }

  @override
  Future<WhatsAppLink> createLinkCode() async {
    createCodeCalls++;
    state = WhatsAppLink(available: true, linkCode: _pendingCode);
    return state;
  }

  @override
  Future<void> unlink() async {
    unlinked = true;
    state = const WhatsAppLink(available: true);
  }
}

Future<void> _pumpSettings(
  WidgetTester tester,
  _FakeRepository repo, {
  DateTime Function()? now,
  Future<bool> Function(Uri)? onLaunch,
  Size size = const Size(400, 1200),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        whatsAppRepositoryProvider.overrideWithValue(repo),
        if (now != null) whatsAppClockProvider.overrideWithValue(now),
        if (onLaunch != null)
          whatsAppUrlLauncherProvider.overrideWithValue(onLaunch),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: const WhatsAppSettingsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpProfile(
  WidgetTester tester,
  _FakeRepository repo,
) async {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        whatsAppRepositoryProvider.overrideWithValue(repo),
        authControllerProvider.overrideWith(
          (ref) => _FakeAuthController(
            ref,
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
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

class _FakeAuthController extends AuthController {
  _FakeAuthController(super.ref, this._initial);

  final AuthState _initial;

  @override
  Future<void> bootstrap() async {
    state = _initial;
  }
}
