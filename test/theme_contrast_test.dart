import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:louvor_app/core/theme/app_colors.dart';
import 'package:louvor_app/core/theme/app_status_colors.dart';
import 'package:louvor_app/core/theme/app_theme.dart';

/// Contraste é a parte da acessibilidade que se mede.
///
/// Estes testes existem porque a paleta anterior passava em toda a revisão
/// visual e mesmo assim entregava borda de campo a 1,45:1 — ela estava no
/// código e não na tela. Olho não mede razão de luminância; conta mede.
///
/// Mínimos do WCAG 2.2:
///  - 4.5:1 para texto normal (1.4.3)
///  - 3:1 para a borda que delimita um controle (1.4.11, "non-text contrast")
void main() {
  /// Luminância relativa, conforme a definição do WCAG.
  double luminance(Color c) {
    double channel(double v) {
      final s = v / 255.0;
      return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4) as double;
    }

    return 0.2126 * channel(c.r * 255) +
        0.7152 * channel(c.g * 255) +
        0.0722 * channel(c.b * 255);
  }

  double ratio(Color a, Color b) {
    final x = luminance(a);
    final y = luminance(b);
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
  }

  void expectContrast(
    String what,
    Color foreground,
    Color background,
    double min,
  ) {
    final r = ratio(foreground, background);
    expect(
      r,
      greaterThanOrEqualTo(min),
      reason: '$what: ${r.toStringAsFixed(2)}:1, mínimo $min:1',
    );
  }

  for (final entry in {
    'claro': (AppColors.lightScheme(), AppStatusColors.light),
    'escuro': (AppColors.darkScheme(), AppStatusColors.dark),
  }.entries) {
    final tema = entry.key;
    final s = entry.value.$1;
    final status = entry.value.$2;

    group('contraste no tema $tema', () {
      // Os quatro papéis de estado passam pelo mesmo crivo das cores antigas.
      // Sem isto, acrescentar um verde "que parece bom" repetiria exatamente o
      // erro que criou este arquivo.
      test('os quatro papéis de estado são legíveis', () {
        for (final papel in {
          'sucesso': status.success,
          'atenção': status.warning,
          'erro': status.danger,
          'informação': status.info,
        }.entries) {
          final nome = papel.key;
          final p = papel.value;
          expectContrast(
            '$nome sobre o cartão',
            p.foreground,
            s.surfaceContainerLowest,
            4.5,
          );
          expectContrast('$nome sobre a página', p.foreground, s.surface, 4.5);
          expectContrast(
            'texto do $nome sobre a faixa',
            p.onContainer,
            p.container,
            4.5,
          );
          expectContrast(
            'texto sobre o $nome preenchido',
            p.onForeground,
            p.foreground,
            4.5,
          );
        }
      });

      test('texto sobre a página e sobre o cartão', () {
        expectContrast('principal/página', s.onSurface, s.surface, 4.5);
        expectContrast(
          'principal/cartão',
          s.onSurface,
          s.surfaceContainerLowest,
          4.5,
        );
        expectContrast('secundário/página', s.onSurfaceVariant, s.surface, 4.5);
        expectContrast(
          'secundário/cartão',
          s.onSurfaceVariant,
          s.surfaceContainerLowest,
          4.5,
        );
      });

      test('cores de papel legíveis sobre o cartão', () {
        expectContrast('primária', s.primary, s.surfaceContainerLowest, 4.5);
        expectContrast('erro', s.error, s.surfaceContainerLowest, 4.5);
        expectContrast('atenção', s.tertiary, s.surfaceContainerLowest, 4.5);
      });

      test('texto sobre as tintas de container', () {
        expectContrast('azul', s.onPrimaryContainer, s.primaryContainer, 4.5);
        expectContrast('âmbar', s.onTertiaryContainer, s.tertiaryContainer, 4.5);
        expectContrast('erro', s.onErrorContainer, s.errorContainer, 4.5);
      });

      // As peças em relevo (`AppColors.raised`): o botão secundário e o
      // destrutivo, a opção do chip e da barra de escolha, e a escolhida em
      // cobalto.
      test('texto dos botões e das opções sobre o fundo deles', () {
        final relevo = AppColors.raised(s);
        expectContrast('secundário', s.primary, relevo, 4.5);
        expectContrast('destrutivo', s.error, relevo, 4.5);
        expectContrast('opção', s.onSurface, relevo, 4.5);
        // O botão cheio, o flutuante e a opção escolhida são cobalto com
        // branco nos dois temas.
        expectContrast('cheio', Colors.white, AppColors.brandCobalt, 4.5);
        // O relevo se separa da página: no escuro ele é um degrau acima do
        // cartão, e o fio e a sombra fazem o resto.
        expect(
          relevo,
          isNot(s.surface),
          reason: 'a peça em relevo tem a cor da página',
        );
        // A bolinha do interruptor desligado mostra o estado: 3:1 contra o
        // trilho em relevo.
        final interruptor = (s.brightness == Brightness.light
                ? AppTheme.light
                : AppTheme.dark)
            .switchTheme;
        expectContrast(
          'interruptor',
          interruptor.thumbColor!.resolve(<WidgetState>{})!,
          interruptor.trackColor!.resolve(<WidgetState>{})!,
          3,
        );
      });

      // O que falhava antes: a borda do campo e do chip, que é o que diz onde
      // o controle começa.
      test('borda de controle tem 3:1 contra tudo que fica atrás dela', () {
        expectContrast('outline/cartão', s.outline, s.surfaceContainerLowest, 3);
        expectContrast('outline/fill do campo', s.outline, s.surfaceContainerLow, 3);
        expectContrast('outline/página', s.outline, s.surface, 3);
      });

      test('o bloco rebaixado existe e o texto dele se lê', () {
        final fundo = AppColors.sunken(s);
        expectContrast(
          'texto de apoio no bloco',
          s.onSurfaceVariant,
          fundo,
          4.5,
        );
        if (s.brightness == Brightness.light) {
          // No claro ele era 1,08:1 contra a página, e o bloco sumia.
          final separacao = ratio(fundo, s.surface);
          expect(
            separacao,
            greaterThanOrEqualTo(1.1),
            reason: 'separação bloco/página: ${separacao.toStringAsFixed(3)}:1',
          );
        }
      });

      test('o cartão se distingue da página sem depender da borda', () {
        // Sutil por natureza -- não é texto, e um degrau forte demais viraria
        // listra. O que não pode é ser a mesma cor: o par anterior dava
        // 1,055:1 no claro e 1,034:1 no escuro.
        final separacao = ratio(s.surfaceContainerLowest, s.surface);
        expect(
          separacao,
          greaterThanOrEqualTo(1.1),
          reason: 'separação cartão/página: ${separacao.toStringAsFixed(3)}:1',
        );
      });

      test('o cartão é mais claro que a página no escuro, e não mais escuro',
          () {
        // A inversão de elevação fazia o cartão ler como buraco. Vale nos dois
        // temas: no claro o cartão é branco sobre cinza; no escuro, cinza sobre
        // quase-preto.
        expect(
          luminance(s.surfaceContainerLowest),
          greaterThan(luminance(s.surface)),
          reason: 'o cartão precisa ficar um passo acima da página',
        );
      });

      test('a manchete é legível nos dois extremos do gradiente', () {
        // Gradiente é o caso em que medir "a cor de fundo" não basta: o texto
        // atravessa a rampa inteira, e o que passa numa ponta pode reprovar na
        // outra. Por isso os dois extremos entram separados — e por isso a
        // rampa é curta, para que os dois caibam no mesmo orçamento.
        for (final fundo in AppColors.heroRamp(s.brightness)) {
          expectContrast('branco sobre a manchete', AppColors.onHero, fundo, 4.5);
          expectContrast(
            'texto de apoio sobre a manchete',
            AppColors.onHeroVariant,
            fundo,
            4.5,
          );
          // A manchete não tem borda: quem a separa da página é só a cor.
          // O piso não é um número escolhido a dedo — é a separação que um
          // cartão comum já entrega. A manchete está **acima** do cartão na
          // hierarquia, então não pode se destacar menos que ele.
          final separacao = ratio(fundo, s.surface);
          final cartao = ratio(s.surfaceContainerLowest, s.surface);
          expect(
            separacao,
            greaterThanOrEqualTo(cartao),
            reason: 'manchete/página: ${separacao.toStringAsFixed(3)}:1, '
                'cartão/página: ${cartao.toStringAsFixed(3)}:1',
          );
        }
      });

      test('o botão da manchete é legível sobre ela', () {
        // "Ver detalhes" é lima com texto em tinta, e é o mesmo par nos dois
        // temas -- a manchete é escura nos dois.
        expectContrast(
          'texto do botão sobre a lima',
          AppColors.brandInk,
          AppColors.brandLime,
          4.5,
        );
        for (final fundo in AppColors.heroRamp(s.brightness)) {
          // O botão é um controle sobre a manchete: 3:1 de contraste não
          // textual, para a forma dele existir sem depender de borda.
          expectContrast(
            'a lima do botão contra a manchete',
            AppColors.brandLime,
            fundo,
            3,
          );
        }
      });
    });
  }
}
