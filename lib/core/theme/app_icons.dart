import 'package:flutter/widgets.dart';

/// Os ícones do app: Phosphor, de traço suave.
///
/// As fontes estão em `assets/fonts` (ver pubspec), sem o pacote
/// `phosphor_flutter`: o código dele estende `IconData`, que no Flutter 3.44
/// virou classe `final`, e o app deixaria de compilar. Cada ícone é um
/// `IconData` comum, o que mantém o corte de ícones não usados no build.
///
/// Peso Regular por padrão; `…Fill` quando o cheio diz um estado (estrela
/// marcada, check confirmado, fixado); `…Duotone` só para a aba escolhida da
/// navegação, desenhado por [AppIcon].
///
/// Ícone novo: acrescente a constante com o codepoint de
/// `lib/src/phosphor_icons_<peso>.dart` do pacote `phosphor_flutter` 2.1.0
/// (as fontes daqui são as dele).
abstract final class AppIcons {
  static const arrowCircleDown =
      IconData(0xe028, fontFamily: 'PhosphorRegular');
  static const arrowClockwise = IconData(0xe036, fontFamily: 'PhosphorRegular');
  static const arrowCounterClockwise =
      IconData(0xe038, fontFamily: 'PhosphorRegular');
  static const arrowRight = IconData(0xe06c, fontFamily: 'PhosphorRegular');
  static const arrowSquareOut = IconData(0xe5de, fontFamily: 'PhosphorRegular');
  static const arrowsDownUp = IconData(0xe098, fontFamily: 'PhosphorRegular');
  static const arrowsInLineVertical =
      IconData(0xe532, fontFamily: 'PhosphorRegular');
  static const arrowsLeftRight =
      IconData(0xe0a0, fontFamily: 'PhosphorRegular');
  static const arrowsSplit = IconData(0xed3c, fontFamily: 'PhosphorRegular');
  static const article = IconData(0xe0a8, fontFamily: 'PhosphorRegular');
  static const bell = IconData(0xe0ce, fontFamily: 'PhosphorRegular');
  static const bellRinging = IconData(0xe5e8, fontFamily: 'PhosphorRegular');
  static const bellSlash = IconData(0xe0d4, fontFamily: 'PhosphorRegular');
  static const bookOpen = IconData(0xe0e6, fontFamily: 'PhosphorRegular');
  static const broadcast = IconData(0xe0f2, fontFamily: 'PhosphorRegular');
  static const cake = IconData(0xe780, fontFamily: 'PhosphorRegular');
  static const calendar = IconData(0xe108, fontFamily: 'PhosphorRegular');
  static const calendarBlank = IconData(0xe10a, fontFamily: 'PhosphorRegular');
  static const calendarCheck = IconData(0xe712, fontFamily: 'PhosphorRegular');
  static const calendarDots = IconData(0xe7b4, fontFamily: 'PhosphorRegular');
  static const calendarPlus = IconData(0xe714, fontFamily: 'PhosphorRegular');
  static const calendarX = IconData(0xe10c, fontFamily: 'PhosphorRegular');
  static const camera = IconData(0xe10e, fontFamily: 'PhosphorRegular');
  static const caretDown = IconData(0xe136, fontFamily: 'PhosphorRegular');
  static const caretLeft = IconData(0xe138, fontFamily: 'PhosphorRegular');
  static const caretRight = IconData(0xe13a, fontFamily: 'PhosphorRegular');
  static const caretUp = IconData(0xe13c, fontFamily: 'PhosphorRegular');
  static const caretUpDown = IconData(0xe140, fontFamily: 'PhosphorRegular');
  static const chartLineUp = IconData(0xe156, fontFamily: 'PhosphorRegular');
  static const chatCircle = IconData(0xe168, fontFamily: 'PhosphorRegular');
  static const check = IconData(0xe182, fontFamily: 'PhosphorRegular');
  static const checkCircle = IconData(0xe184, fontFamily: 'PhosphorRegular');
  static const church = IconData(0xecea, fontFamily: 'PhosphorRegular');
  static const circle = IconData(0xe18a, fontFamily: 'PhosphorRegular');
  static const circleHalf = IconData(0xe18c, fontFamily: 'PhosphorRegular');
  static const clipboard = IconData(0xe196, fontFamily: 'PhosphorRegular');
  static const clock = IconData(0xe19a, fontFamily: 'PhosphorRegular');
  static const clockCounterClockwise =
      IconData(0xe1a0, fontFamily: 'PhosphorRegular');
  static const cloud = IconData(0xe1aa, fontFamily: 'PhosphorRegular');
  static const cloudArrowDown = IconData(0xe1ac, fontFamily: 'PhosphorRegular');
  static const cloudSlash = IconData(0xe1b6, fontFamily: 'PhosphorRegular');
  static const cloudWarning = IconData(0xea98, fontFamily: 'PhosphorRegular');
  static const compass = IconData(0xe1c8, fontFamily: 'PhosphorRegular');
  static const copy = IconData(0xe1ca, fontFamily: 'PhosphorRegular');
  static const couch = IconData(0xe7f6, fontFamily: 'PhosphorRegular');
  static const database = IconData(0xe1de, fontFamily: 'PhosphorRegular');
  static const desktop = IconData(0xe560, fontFamily: 'PhosphorRegular');
  static const deviceMobile = IconData(0xe1e0, fontFamily: 'PhosphorRegular');
  static const dotsSix = IconData(0xe794, fontFamily: 'PhosphorRegular');
  static const dotsThreeVertical =
      IconData(0xe208, fontFamily: 'PhosphorRegular');
  static const downloadSimple = IconData(0xe20c, fontFamily: 'PhosphorRegular');
  static const envelope = IconData(0xe214, fontFamily: 'PhosphorRegular');
  static const eye = IconData(0xe220, fontFamily: 'PhosphorRegular');
  static const eyeSlash = IconData(0xe224, fontFamily: 'PhosphorRegular');
  static const fingerprint = IconData(0xe23e, fontFamily: 'PhosphorRegular');
  static const flag = IconData(0xe244, fontFamily: 'PhosphorRegular');
  static const floppyDisk = IconData(0xe248, fontFamily: 'PhosphorRegular');
  static const funnel = IconData(0xe266, fontFamily: 'PhosphorRegular');
  static const gauge = IconData(0xe628, fontFamily: 'PhosphorRegular');
  static const gavel = IconData(0xea32, fontFamily: 'PhosphorRegular');
  static const globe = IconData(0xe288, fontFamily: 'PhosphorRegular');
  static const guitar = IconData(0xea8a, fontFamily: 'PhosphorRegular');
  static const handHeart = IconData(0xe810, fontFamily: 'PhosphorRegular');
  static const handTap = IconData(0xec90, fontFamily: 'PhosphorRegular');
  static const hardDrives = IconData(0xe2a0, fontFamily: 'PhosphorRegular');
  static const headphones = IconData(0xe2a6, fontFamily: 'PhosphorRegular');
  static const hourglass = IconData(0xe2b2, fontFamily: 'PhosphorRegular');
  static const house = IconData(0xe2c2, fontFamily: 'PhosphorRegular');
  static const identificationBadge =
      IconData(0xe6f6, fontFamily: 'PhosphorRegular');
  static const images = IconData(0xe836, fontFamily: 'PhosphorRegular');
  static const info = IconData(0xe2ce, fontFamily: 'PhosphorRegular');
  static const key = IconData(0xe2d6, fontFamily: 'PhosphorRegular');
  static const lightbulb = IconData(0xe2dc, fontFamily: 'PhosphorRegular');
  static const lightning = IconData(0xe2de, fontFamily: 'PhosphorRegular');
  static const link = IconData(0xe2e2, fontFamily: 'PhosphorRegular');
  static const listChecks = IconData(0xeadc, fontFamily: 'PhosphorRegular');
  static const listPlus = IconData(0xe2f8, fontFamily: 'PhosphorRegular');
  static const lock = IconData(0xe2fa, fontFamily: 'PhosphorRegular');
  static const lockOpen = IconData(0xe306, fontFamily: 'PhosphorRegular');
  static const magnifyingGlass =
      IconData(0xe30c, fontFamily: 'PhosphorRegular');
  static const magnifyingGlassMinus =
      IconData(0xe30e, fontFamily: 'PhosphorRegular');
  static const magnifyingGlassPlus =
      IconData(0xe310, fontFamily: 'PhosphorRegular');
  static const mapPin = IconData(0xe316, fontFamily: 'PhosphorRegular');
  static const medal = IconData(0xe320, fontFamily: 'PhosphorRegular');
  static const megaphone = IconData(0xe324, fontFamily: 'PhosphorRegular');
  static const metronome = IconData(0xec8e, fontFamily: 'PhosphorRegular');
  static const microphone = IconData(0xe326, fontFamily: 'PhosphorRegular');
  static const minus = IconData(0xe32a, fontFamily: 'PhosphorRegular');
  static const minusCircle = IconData(0xe32c, fontFamily: 'PhosphorRegular');
  static const moon = IconData(0xe330, fontFamily: 'PhosphorRegular');
  static const musicNote = IconData(0xe33c, fontFamily: 'PhosphorRegular');
  static const musicNotes = IconData(0xe340, fontFamily: 'PhosphorRegular');
  static const note = IconData(0xe348, fontFamily: 'PhosphorRegular');
  static const notePencil = IconData(0xe34c, fontFamily: 'PhosphorRegular');
  static const palette = IconData(0xe6c8, fontFamily: 'PhosphorRegular');
  static const paperPlaneRight =
      IconData(0xe396, fontFamily: 'PhosphorRegular');
  static const pause = IconData(0xe39e, fontFamily: 'PhosphorRegular');
  static const pauseCircle = IconData(0xe3a0, fontFamily: 'PhosphorRegular');
  static const pencilSimple = IconData(0xe3b4, fontFamily: 'PhosphorRegular');
  static const phone = IconData(0xe3b8, fontFamily: 'PhosphorRegular');
  static const pianoKeys = IconData(0xe9c8, fontFamily: 'PhosphorRegular');
  static const play = IconData(0xe3d0, fontFamily: 'PhosphorRegular');
  static const playCircle = IconData(0xe3d2, fontFamily: 'PhosphorRegular');
  static const playlist = IconData(0xe6aa, fontFamily: 'PhosphorRegular');
  static const plus = IconData(0xe3d4, fontFamily: 'PhosphorRegular');
  static const plusCircle = IconData(0xe3d6, fontFamily: 'PhosphorRegular');
  static const pushPin = IconData(0xe3e2, fontFamily: 'PhosphorRegular');
  static const question = IconData(0xe3e8, fontFamily: 'PhosphorRegular');
  static const repeat = IconData(0xe3f6, fontFamily: 'PhosphorRegular');
  static const robot = IconData(0xe762, fontFamily: 'PhosphorRegular');
  static const scales = IconData(0xe750, fontFamily: 'PhosphorRegular');
  static const shareNetwork = IconData(0xe408, fontFamily: 'PhosphorRegular');
  static const shield = IconData(0xe40a, fontFamily: 'PhosphorRegular');
  static const shieldWarning = IconData(0xe412, fontFamily: 'PhosphorRegular');
  static const signOut = IconData(0xe42a, fontFamily: 'PhosphorRegular');
  static const slidersHorizontal =
      IconData(0xe434, fontFamily: 'PhosphorRegular');
  static const sparkle = IconData(0xe6a2, fontFamily: 'PhosphorRegular');
  static const speakerHigh = IconData(0xe44a, fontFamily: 'PhosphorRegular');
  static const speakerSlash = IconData(0xe45a, fontFamily: 'PhosphorRegular');
  static const squaresFour = IconData(0xe464, fontFamily: 'PhosphorRegular');
  static const stack = IconData(0xe466, fontFamily: 'PhosphorRegular');
  static const star = IconData(0xe46a, fontFamily: 'PhosphorRegular');
  static const stop = IconData(0xe46c, fontFamily: 'PhosphorRegular');
  static const sun = IconData(0xe472, fontFamily: 'PhosphorRegular');
  static const tag = IconData(0xe478, fontFamily: 'PhosphorRegular');
  static const thermometer = IconData(0xe5c6, fontFamily: 'PhosphorRegular');
  static const timer = IconData(0xe492, fontFamily: 'PhosphorRegular');
  static const trash = IconData(0xe4a6, fontFamily: 'PhosphorRegular');
  static const tray = IconData(0xe4aa, fontFamily: 'PhosphorRegular');
  static const triangle = IconData(0xe4b0, fontFamily: 'PhosphorRegular');
  static const user = IconData(0xe4c2, fontFamily: 'PhosphorRegular');
  static const userCheck = IconData(0xeafa, fontFamily: 'PhosphorRegular');
  static const userMinus = IconData(0xe4ce, fontFamily: 'PhosphorRegular');
  static const userPlus = IconData(0xe4d0, fontFamily: 'PhosphorRegular');
  static const userSound = IconData(0xeca8, fontFamily: 'PhosphorRegular');
  static const users = IconData(0xe4d6, fontFamily: 'PhosphorRegular');
  static const usersThree = IconData(0xe68e, fontFamily: 'PhosphorRegular');
  static const videoCamera = IconData(0xe4da, fontFamily: 'PhosphorRegular');
  static const warning = IconData(0xe4e0, fontFamily: 'PhosphorRegular');
  static const warningCircle = IconData(0xe4e2, fontFamily: 'PhosphorRegular');
  static const x = IconData(0xe4f6, fontFamily: 'PhosphorRegular');

  static const checkCircleFill = IconData(0xe184, fontFamily: 'PhosphorFill');
  static const infoFill = IconData(0xe2ce, fontFamily: 'PhosphorFill');
  static const pushPinFill = IconData(0xe3e2, fontFamily: 'PhosphorFill');
  static const starFill = IconData(0xe46a, fontFamily: 'PhosphorFill');
  static const warningCircleFill = IconData(0xe4e2, fontFamily: 'PhosphorFill');

  static const calendarBlankDuotone =
      IconData(0xe10b, fontFamily: 'PhosphorDuotone');
  static const calendarXDuotone =
      IconData(0xe10d, fontFamily: 'PhosphorDuotone');
  static const houseDuotone = IconData(0xe2c3, fontFamily: 'PhosphorDuotone');
  static const lightbulbDuotone =
      IconData(0xe2dd, fontFamily: 'PhosphorDuotone');
  static const linkDuotone = IconData(0xe2e3, fontFamily: 'PhosphorDuotone');
  static const musicNotesDuotone =
      IconData(0xe341, fontFamily: 'PhosphorDuotone');
  static const scalesDuotone = IconData(0xe751, fontFamily: 'PhosphorDuotone');
  static const usersThreeDuotone =
      IconData(0xe68f, fontFamily: 'PhosphorDuotone');

  /// A camada de fundo de cada ícone duotone, pelo codepoint do traço, desenhada a 20% por [AppIcon].
  static const Map<int, IconData> duotoneBackground = {
    0xe10b: IconData(0xe10a, fontFamily: 'PhosphorDuotone'),
    0xe10d: IconData(0xe10c, fontFamily: 'PhosphorDuotone'),
    0xe2c3: IconData(0xe2c2, fontFamily: 'PhosphorDuotone'),
    0xe2dd: IconData(0xe2dc, fontFamily: 'PhosphorDuotone'),
    0xe2e3: IconData(0xe2e2, fontFamily: 'PhosphorDuotone'),
    0xe341: IconData(0xe340, fontFamily: 'PhosphorDuotone'),
    0xe751: IconData(0xe750, fontFamily: 'PhosphorDuotone'),
    0xe68f: IconData(0xe68e, fontFamily: 'PhosphorDuotone'),
  };
}

/// Um [Icon] que sabe desenhar os ícones duotone de [AppIcons]: a camada de
/// fundo a 20% da cor e o traço por cima. Para os outros, é só um [Icon].
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size, this.color});

  final IconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final background = icon.fontFamily == 'PhosphorDuotone'
        ? AppIcons.duotoneBackground[icon.codePoint]
        : null;
    final front = Icon(icon, size: size, color: color);
    if (background == null) return front;
    final tint = color ?? IconTheme.of(context).color;
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(background, size: size, color: tint?.withValues(alpha: 0.2)),
        front,
      ],
    );
  }
}
