import 'package:flutter/material.dart';

/// Tokens de cor da identidade Pauta (claro e escuro).
///
/// **A marca é cobalto e lima** (12/2026, com a mínima caligráfica no lugar do
/// p de "pauta"). Os cinco valores que a definem aparecem aqui literalmente,
/// cada um no papel em que faz trabalho:
///
/// | `#2448D8` | cobalto          | `primary` no claro; o ícone e a abertura |
/// | `#1C3187` | cobalto profundo | tinta de container no escuro; a base da manchete |
/// | `#0E1A3A` | tinta            | o texto no claro; o texto sobre a lima |
/// | `#DCE3FF` | suave            | a tinta clara do cobalto |
/// | `#CBEF5B` | lima             | a cor de contraste: a nota da abertura e o botão da manchete |
/// | `#22C55E` | verde            | `success` do tema escuro |
///
/// **A lima só vai sobre o cobalto, o marinho ou com tinta por cima.** Sobre o
/// papel ela dá 1,2:1 e some; como fundo de um botão com texto em tinta ela dá
/// 13:1, e sobre o cobalto da manchete, 5,4:1. Por isso ela não é `primary`
/// nem `tertiary` de nenhum tema: é a peça de destaque dentro do que já é da
/// marca.
///
/// **No claro, a página é papel e o texto é tinta.** Os neutros de superfície
/// são quentes (a família do `#F4F2EC`, matiz 45, a mesma do site, que é papel
/// de partitura); os de texto e de borda são uma ardósia fria (matiz 226), a
/// família da tinta. No escuro inverte: superfícies marinho e texto em papel.
///
/// **A troca de violeta para cobalto foi feita a luminância constante**, como
/// a de azul para violeta antes dela. Cada neutro é o anterior com a matiz e a
/// saturação novas e a claridade reajustada até a luminância relativa (WCAG)
/// bater com a de antes. Com a luminância presa, **toda a arquitetura tonal
/// abaixo sobrevive intacta à mudança de marca**, e os contrastes que
/// `test/theme_contrast_test.dart` cobra continuam onde estavam.
///
/// **A página é um passo mais funda que o cartão** porque o cartão não tem
/// sombra. Não é gosto: com a sombra removida, é a diferença de cor que passa a
/// sustentar sozinha a forma do cartão. Cor e elevação são o mesmo orçamento —
/// gastar menos numa exige gastar mais na outra.
///
/// Três regras sustentam a paleta, e cada uma existe porque uma versão anterior
/// falhava nela:
///
/// 1. **O cartão fica um passo acima da página, nos dois temas.** No escuro
///    isso inverte a ordem do Material 3 (lá `surfaceContainerLowest` é mais
///    escuro que `surface`), e a inversão é deliberada: o app usa esse token
///    como "a superfície do cartão", e seguir o M3 fazia o cartão ficar mais
///    escuro que a página — lido como buraco, não como cartão.
/// 2. **Borda de controle tem 3:1** contra o que está atrás dela (WCAG 1.4.11,
///    "non-text contrast"). O `outline` antigo dava 1,45:1 sobre o campo: a
///    borda existia no código e não na tela.
/// 3. **Fundo e cartão precisam se distinguir sem depender só da borda.** O par
///    antigo (#F7F9FC / #FFFFFF) era 1,055:1 — praticamente a mesma cor.
class AppColors {
  const AppColors._();

  // --- A marca, antes de virar papel de tema ---
  //
  // Os valores da identidade, nomeados pela cor e não pela função. Todo token
  // abaixo que for exatamente um deles aponta para cá: assim a pergunta "onde
  // está o cobalto da Pauta?" tem uma resposta, e não seis ocorrências do
  // mesmo hexadecimal espalhadas pelo arquivo.

  /// Cobalto. A cor que o app é, e o chão da abertura: splash do Android, boot
  /// da Web e splash do Flutter têm exatamente este valor.
  static const Color brandCobalt = Color(0xFF2448D8);

  /// Cobalto profundo: a base da manchete e a tinta do primário no escuro.
  static const Color brandDeepCobalt = Color(0xFF1C3187);

  /// Tinta. O texto do tema claro e o texto sobre a lima.
  static const Color brandInk = Color(0xFF0E1A3A);

  /// Suave. O claro da marca: tinta de container e texto de apoio sobre o
  /// cobalto.
  static const Color brandSoft = Color(0xFFDCE3FF);

  /// Lima. A cor de contraste — ver a regra dela no topo do arquivo.
  static const Color brandLime = Color(0xFFCBEF5B);

  // --- Light ---

  static const Color lightPrimary = brandCobalt;
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = brandSoft;

  /// A tinta da marca, como texto sobre a tinta clara do cobalto.
  static const Color lightOnPrimaryContainer = brandInk;

  static const Color lightSecondary = Color(0xFF4C546D);
  static const Color lightOnSecondary = Color(0xFFFFFFFF);
  /// O azul suave, e não mais a ardósia (#E4E7F1), que sumia na página e
  /// no cartão (12/2026). O app não usa `FilledButton.tonal`: ver o tema.
  static const Color lightSecondaryContainer = brandSoft;
  static const Color lightOnSecondaryContainer = brandInk;

  /// Âmbar: o papel de **atenção**, que não é erro.
  ///
  /// "Falta o tom desta música", "ninguém escalado ainda", "esta pessoa avisou
  /// que não pode" são coisas para notar, não para se assustar — e usar o
  /// vermelho nelas gastava o alarme em situações comuns. O cobalto não serve:
  /// ele é a cor do que está certo e do que se toca.
  ///
  /// **Não mudou com a marca**, e é de propósito: âmbar é um papel semântico,
  /// não um tom derivado do primário. Girá-lo junto com os neutros só teria
  /// tirado dele a distância que o faz ser lido como aviso.
  static const Color lightTertiary = Color(0xFF9A4E06);
  static const Color lightOnTertiary = Color(0xFFFFFFFF);
  static const Color lightTertiaryContainer = Color(0xFFFDECD3);
  static const Color lightOnTertiaryContainer = Color(0xFF7A3E00);

  static const Color lightError = Color(0xFFB3261E);
  static const Color lightOnError = Color(0xFFFFFFFF);
  static const Color lightErrorContainer = Color(0xFFF9DEDC);
  static const Color lightOnErrorContainer = Color(0xFF410E0B);

  /// Verde: o papel de **deu certo**, e só isso.
  ///
  /// Era o buraco da paleta. "Escala salva", "convite copiado" e "senha
  /// alterada" saíam no cinza-escuro do snackbar padrão, com exatamente o mesmo
  /// peso de "não foi possível carregar" — quem confirmava uma ação tinha de
  /// ler a frase para saber se tinha dado certo. O verde responde antes da
  /// leitura.
  ///
  /// **Não é uma cor de destaque.** Nada nasce verde; ele só aparece depois de
  /// uma ação que terminou bem, e some sozinho. Usar verde para enfeitar
  /// gastaria o sinal.
  ///
  /// O `#22C55E` da marca é claro demais para virar texto sobre o cartão branco
  /// (2,28:1, contra os 4,5:1 exigidos). Ele é o verde do tema **escuro**, onde
  /// a mesma cor entrega 7,5:1; aqui fica a versão escura da mesma matiz.
  static const Color lightSuccess = Color(0xFF0E7B36);
  static const Color lightOnSuccess = Color(0xFFFFFFFF);
  static const Color lightSuccessContainer = Color(0xFFD6F2E1);
  static const Color lightOnSuccessContainer = Color(0xFF0A5224);

  /// A página. Funda o bastante para o cartão branco existir sem sombra.
  static const Color lightSurface = Color(0xFFF0EDE7);
  static const Color lightOnSurface = brandInk;
  static const Color lightOnSurfaceVariant = Color(0xFF52586D);

  /// O cinza dos títulos de bloco, que ficam direto no papel ("Preparação",
  /// "LIDERANÇA", a letra do repertório). O [lightOnSurfaceVariant] dava
  /// 6,0:1 na areia e parecia apagado; este caminho até a tinta chega a 8,9:1
  /// (#373F59), ainda longe dos 14,6:1 dos títulos das linhas (12/2026). No
  /// tema escuro o mesmo caminho clareia.
  static Color sectionLabel(ColorScheme scheme) =>
      Color.lerp(scheme.onSurfaceVariant, scheme.onSurface, 0.4)!;

  /// A superfície do cartão.
  static const Color lightSurfaceContainerLowest = Color(0xFFFFFFFF);

  /// Preenchimento de campo e cartão discreto.
  static const Color lightSurfaceContainerLow = Color(0xFFF7F6F0);
  static const Color lightSurfaceContainer = Color(0xFFE9E5DC);
  static const Color lightSurfaceContainerHigh = Color(0xFFDFDBD1);
  static const Color lightSurfaceContainerHighest = Color(0xFFD5D1C4);

  /// O fundo do bloco rebaixado (`CardSurface.sunken`): "Nenhuma música
  /// escolhida ainda", o recurso sem link.
  ///
  /// **No claro ele fica abaixo da página, e não acima.** Era o
  /// `surfaceContainerLow` nos dois temas, e no claro esse tom (F6F5FC) é mais
  /// claro que a página (EEECF7) e mais escuro que o cartão: a 1,08:1 da
  /// página, o bloco sumia e o texto parecia solto no fundo. Um degrau abaixo
  /// da página dá a mesma separação do cartão branco, mas no sentido de
  /// "rebaixado". No escuro o `surfaceContainerLow` já fica entre a página e o
  /// cartão, e continua.
  ///
  /// **No claro ele é azul, e não bege** (12/2026): o cinza de antes era a
  /// última coisa sem cor da marca na tela. É um passo abaixo do azul suave
  /// dos avisos, o bastante para a separação de 1,1:1 da página.
  static Color sunken(ColorScheme scheme) =>
      scheme.brightness == Brightness.light
          ? lightSunken
          : scheme.surfaceContainerLow;

  static const Color lightSunken = Color(0xFFD4DCFB);

  /// O que se toca e não está escolhido, **em relevo** (12/2026): chip,
  /// botão secundário, trilho da barra de escolha. Branco sobre o papel e,
  /// no escuro, um degrau acima do cartão. O azul suave de antes fazia toda
  /// opção parecer escolhida; o cobalto cheio fica só para a escolhida e
  /// para a ação principal.
  static Color raised(ColorScheme scheme) =>
      scheme.brightness == Brightness.light
          ? scheme.surfaceContainerLowest
          : scheme.surfaceContainer;

  /// O fio azulado da peça em relevo. Decorativo: quem diz o que a peça é
  /// são o texto e o preenchimento da escolhida, então não precisa dos 3:1.
  static Color raisedEdge(ColorScheme scheme) =>
      // 0.28 até 15/12/2026: o fio azul destacava toda ação secundária.
      scheme.primary.withValues(alpha: 0.18);

  /// A sombra da peça em relevo: tinta no claro, porque o preto sujava o
  /// papel.
  static Color raisedShadow(ColorScheme scheme) =>
      scheme.brightness == Brightness.light
          // A meia força (15/12/2026): inteira, a sombra pesava em cada botão.
          ? brandInk.withValues(alpha: 0.5)
          : scheme.shadow;

  /// O botão cheio e o chip desligados: o cobalto aguado sobre o cartão.
  static Color disabledFill(ColorScheme scheme) => Color.alphaBlend(
        scheme.primary.withValues(alpha: 0.12),
        scheme.surfaceContainerLowest,
      );

  static Color disabledText(ColorScheme scheme) =>
      scheme.onSurfaceVariant.withValues(alpha: 0.75);

  /// Borda de controle: campo, botão contornado, o que se toca. 3:1.
  static const Color lightOutline = Color(0xFF7A8196);

  /// Fio de divisão entre blocos, e a borda de cabelo do cartão sem sombra.
  /// Decorativo — separa, não delimita um controle, então não precisa dos 3:1.
  /// Era #E5E2DA (1,29:1 no branco); com o painel branco sobre o papel
  /// (12/2026) desceu um passo, para a borda do painel aparecer.
  static const Color lightOutlineVariant = Color(0xFFDCD8CF);

  static const Color lightInverseSurface = Color(0xFF171F36);
  static const Color lightOnInverseSurface = Color(0xFFF6F5EF);
  static const Color lightInversePrimary = Color(0xFF9EB2FF);
  static const Color lightScrim = Color(0xFF000000);
  static const Color lightShadow = Color(0xFF000000);

  // --- Dark ---
  static const Color darkPrimary = Color(0xFF9EB2FF);
  static const Color darkOnPrimary = brandInk;

  /// O cobalto profundo da marca, como tinta de container no escuro.
  static const Color darkPrimaryContainer = brandDeepCobalt;

  /// O suave da marca, no valor exato, sobre o cobalto profundo.
  static const Color darkOnPrimaryContainer = brandSoft;

  static const Color darkSecondary = Color(0xFFADB5CD);
  static const Color darkOnSecondary = Color(0xFF1E2846);
  /// Ver [lightSecondaryContainer]: o cobalto profundo, como o container do
  /// primário.
  static const Color darkSecondaryContainer = brandDeepCobalt;
  static const Color darkOnSecondaryContainer = brandSoft;

  static const Color darkTertiary = Color(0xFFF0B357);
  static const Color darkOnTertiary = Color(0xFF412402);
  static const Color darkTertiaryContainer = Color(0xFF5A3405);
  static const Color darkOnTertiaryContainer = Color(0xFFFDECD3);

  static const Color darkError = Color(0xFFF2B8B5);
  static const Color darkOnError = Color(0xFF601410);
  static const Color darkErrorContainer = Color(0xFF8C1D18);
  static const Color darkOnErrorContainer = Color(0xFFF9DEDC);

  /// O verde da marca, no valor exato. Ver a nota em [lightSuccess].
  static const Color darkSuccess = Color(0xFF22C55E);
  static const Color darkOnSuccess = Color(0xFF043215);
  static const Color darkSuccessContainer = Color(0xFF124926);
  static const Color darkOnSuccessContainer = Color(0xFFCAF2D9);

  /// A página, e o ponto mais escuro do tema.
  ///
  /// Quase preto, mas **marinho, nunca cinza** — no escuro é onde o traço de
  /// matiz mais aparece, e um cinza puro faria o cobalto da marca parecer um
  /// adesivo colado por cima.
  static const Color darkSurface = Color(0xFF080B14);
  static const Color darkOnSurface = Color(0xFFF0EDE3);
  static const Color darkOnSurfaceVariant = Color(0xFFA8AFC5);

  /// A superfície do cartão — **mais clara** que a página, ao contrário do que
  /// o nome do Material 3 sugere. Ver a regra 1 no topo do arquivo.
  static const Color darkSurfaceContainerLowest = Color(0xFF161B2E);

  /// Preenchimento de campo e cartão discreto: acima da página, abaixo do
  /// cartão.
  static const Color darkSurfaceContainerLow = Color(0xFF0E1321);
  static const Color darkSurfaceContainer = Color(0xFF1C2238);
  static const Color darkSurfaceContainerHigh = Color(0xFF262E46);
  static const Color darkSurfaceContainerHighest = Color(0xFF2E3753);

  static const Color darkOutline = Color(0xFF616B8C);
  static const Color darkOutlineVariant = Color(0xFF283048);

  static const Color darkInverseSurface = Color(0xFFEFECE1);
  static const Color darkOnInverseSurface = Color(0xFF151C31);
  static const Color darkInversePrimary = brandCobalt;
  static const Color darkScrim = Color(0xFF000000);
  static const Color darkShadow = Color(0xFF000000);

  // --- A manchete ---
  //
  // **A única superfície do app que é escura nos dois temas.** A próxima
  // escala é a razão de a agenda existir, e ela precisava de um degrau de
  // hierarquia acima do cartão comum — que no tema claro já é branco, o ponto
  // mais alto da escala de superfícies. Não havia para onde subir clareando.
  //
  // Subiu escurecendo: o cobalto da marca vira o chão da manchete, e
  // o texto passa a ser branco. É o mesmo movimento do `inverseSurface` do
  // Material (a superfície que se destaca invertendo, e não somando tinta),
  // com a diferença de que aqui ela carrega a cor da marca em vez do neutro.
  //
  // **O gradiente é curto de propósito** — dois passos da mesma matiz, não um
  // arco-íris. O que ele faz é dar profundidade ao bloco sem que nenhuma parte
  // da área fique com contraste diferente da outra: os dois extremos foram
  // escolhidos para que branco e [onHeroVariant] passem o mínimo do WCAG sobre
  // **qualquer** ponto da rampa, e não só sobre a média. `theme_contrast_test`
  // cobra os dois extremos separadamente.
  //
  // No escuro a rampa desce um pouco mais: sobre a página quase preta, o
  // cobalto do tema claro brilharia como um anúncio.

  // Do escuro (canto de cima, à esquerda) para o claro (canto de baixo, à
  // direita) desde 12/2026: a estampa de instrumentos mora à direita, e é lá
  // que o cartão clareia. Mais claro que o cobalto da marca não dá: o
  // [onHeroVariant] cai abaixo de 4,5:1.
  static const Color lightHeroTop = brandDeepCobalt;
  static const Color lightHeroBottom = brandCobalt;
  static const Color darkHeroTop = Color(0xFF162459);
  static const Color darkHeroBottom = Color(0xFF233B97);

  /// Texto sobre a manchete: o que se lê primeiro.
  static const Color onHero = Color(0xFFFFFFFF);

  /// Texto de apoio sobre a manchete.
  ///
  /// Um azul-claro opaco, e não branco com alfa: sobre um gradiente, o alfa
  /// entrega um contraste diferente em cada ponto da rampa — o que passa em
  /// cima reprova embaixo. Uma cor opaca tem uma razão só, e ela é medida.
  static const Color onHeroVariant = Color(0xFFCBD5FF);

  /// A rampa da manchete, do topo para a base.
  static LinearGradient heroGradient(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: dark
          ? const [darkHeroTop, darkHeroBottom]
          : const [lightHeroTop, lightHeroBottom],
    );
  }

  /// Os dois extremos da rampa, para quem precisa medir contraste contra ela.
  static List<Color> heroRamp(Brightness brightness) {
    return brightness == Brightness.dark
        ? const [darkHeroTop, darkHeroBottom]
        : const [lightHeroTop, lightHeroBottom];
  }

  static ColorScheme lightScheme() {
    return const ColorScheme(
      brightness: Brightness.light,
      primary: lightPrimary,
      onPrimary: lightOnPrimary,
      primaryContainer: lightPrimaryContainer,
      onPrimaryContainer: lightOnPrimaryContainer,
      secondary: lightSecondary,
      onSecondary: lightOnSecondary,
      secondaryContainer: lightSecondaryContainer,
      onSecondaryContainer: lightOnSecondaryContainer,
      tertiary: lightTertiary,
      onTertiary: lightOnTertiary,
      tertiaryContainer: lightTertiaryContainer,
      onTertiaryContainer: lightOnTertiaryContainer,
      error: lightError,
      onError: lightOnError,
      errorContainer: lightErrorContainer,
      onErrorContainer: lightOnErrorContainer,
      surface: lightSurface,
      onSurface: lightOnSurface,
      onSurfaceVariant: lightOnSurfaceVariant,
      surfaceContainerLowest: lightSurfaceContainerLowest,
      surfaceContainerLow: lightSurfaceContainerLow,
      surfaceContainer: lightSurfaceContainer,
      surfaceContainerHigh: lightSurfaceContainerHigh,
      surfaceContainerHighest: lightSurfaceContainerHighest,
      outline: lightOutline,
      outlineVariant: lightOutlineVariant,
      inverseSurface: lightInverseSurface,
      onInverseSurface: lightOnInverseSurface,
      inversePrimary: lightInversePrimary,
      scrim: lightScrim,
      shadow: lightShadow,
    );
  }

  static ColorScheme darkScheme() {
    return const ColorScheme(
      brightness: Brightness.dark,
      primary: darkPrimary,
      onPrimary: darkOnPrimary,
      primaryContainer: darkPrimaryContainer,
      onPrimaryContainer: darkOnPrimaryContainer,
      secondary: darkSecondary,
      onSecondary: darkOnSecondary,
      secondaryContainer: darkSecondaryContainer,
      onSecondaryContainer: darkOnSecondaryContainer,
      tertiary: darkTertiary,
      onTertiary: darkOnTertiary,
      tertiaryContainer: darkTertiaryContainer,
      onTertiaryContainer: darkOnTertiaryContainer,
      error: darkError,
      onError: darkOnError,
      errorContainer: darkErrorContainer,
      onErrorContainer: darkOnErrorContainer,
      surface: darkSurface,
      onSurface: darkOnSurface,
      onSurfaceVariant: darkOnSurfaceVariant,
      surfaceContainerLowest: darkSurfaceContainerLowest,
      surfaceContainerLow: darkSurfaceContainerLow,
      surfaceContainer: darkSurfaceContainer,
      surfaceContainerHigh: darkSurfaceContainerHigh,
      surfaceContainerHighest: darkSurfaceContainerHighest,
      outline: darkOutline,
      outlineVariant: darkOutlineVariant,
      inverseSurface: darkInverseSurface,
      onInverseSurface: darkOnInverseSurface,
      inversePrimary: darkInversePrimary,
      scrim: darkScrim,
      shadow: darkShadow,
    );
  }
}
