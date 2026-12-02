/// O estado dos avisos individuais pelo WhatsApp da pessoa logada.
///
/// Espelha `GET /users/me/whatsapp` e `POST /users/me/whatsapp/link-code`.
/// O servidor decide se a integração está ligada (`available`), se há um
/// número vinculado (`linked`) e se existe um código aguardando envio
/// (`linkCode`); o app só apresenta e acompanha.
class WhatsAppLink {
  const WhatsAppLink({
    required this.available,
    this.linked,
    this.linkCode,
  });

  /// Falso quando o servidor não está configurado para mandar avisos pelo
  /// WhatsApp. Nesse caso a linha nem aparece no Perfil.
  final bool available;

  /// Número já vinculado pela própria pessoa, ou nulo se desligado.
  final WhatsAppLinkedPhone? linked;

  /// Código pendente gerado para vincular o número, ou nulo.
  final WhatsAppLinkCode? linkCode;

  bool get isLinked => linked != null;

  /// Há um código pendente que ainda não venceu e o vínculo ainda não fechou.
  bool hasPendingCode(DateTime now) =>
      available &&
      linked == null &&
      linkCode != null &&
      linkCode!.expiresAt.isAfter(now);

  factory WhatsAppLink.fromJson(Map<String, dynamic> json) {
    final linked = json['linked'] as Map<String, dynamic>?;
    final linkCode = json['linkCode'] as Map<String, dynamic>?;
    return WhatsAppLink(
      available: json['available'] == true,
      linked: linked == null ? null : WhatsAppLinkedPhone.fromJson(linked),
      linkCode: linkCode == null ? null : WhatsAppLinkCode.fromJson(linkCode),
    );
  }

  static const off = WhatsAppLink(available: false);
}

class WhatsAppLinkedPhone {
  const WhatsAppLinkedPhone({
    required this.phone,
    this.linkedAt,
  });

  /// Só dígitos com DDI, como o servidor devolve (`5527998217807`).
  final String phone;
  final DateTime? linkedAt;

  String get formattedPhone => formatWhatsAppNumber(phone);

  factory WhatsAppLinkedPhone.fromJson(Map<String, dynamic> json) {
    return WhatsAppLinkedPhone(
      phone: json['phone'] as String,
      linkedAt: switch (json['linkedAt']) {
        final String at => DateTime.parse(at).toLocal(),
        _ => null,
      },
    );
  }
}

class WhatsAppLinkCode {
  const WhatsAppLinkCode({
    required this.code,
    required this.expiresAt,
    required this.url,
  });

  final String code;
  final DateTime expiresAt;

  /// Conversa `wa.me` com o número do Pauta e a mensagem com o código pronta.
  final String url;

  factory WhatsAppLinkCode.fromJson(Map<String, dynamic> json) {
    return WhatsAppLinkCode(
      code: json['code'] as String,
      expiresAt: DateTime.parse(json['expiresAt'] as String).toLocal(),
      url: json['url'] as String,
    );
  }
}

/// `5527998217807` → `+55 27 99821-7807`. Número de outro formato volta com
/// o `+` e sem máscara: melhor mostrar cru do que agrupar errado.
String formatWhatsAppNumber(String digits) {
  final cleaned = digits.replaceAll(RegExp(r'\D'), '');
  final brazil = RegExp(r'^55(\d{2})(\d{4,5})(\d{4})$').firstMatch(cleaned);
  if (brazil == null) return '+$cleaned';
  return '+55 ${brazil[1]} ${brazil[2]}-${brazil[3]}';
}
