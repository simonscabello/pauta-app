import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_labeled_field.dart';
import '../../../shared/widgets/form_scaffold.dart';
import '../application/auth_controller.dart';
import '../domain/auth_models.dart';
import '../domain/biometric_texts.dart';
import 'auth_form_parts.dart';

/// Um aviso para a próxima abertura do login — hoje, só "sua sessão expirou",
/// vindo da `UnlockScreen`. Quem o põe já foi desmontado quando o login abre,
/// por isso ele mora num provider e não num parâmetro de rota.
final loginNoticeProvider = StateProvider<String?>((ref) => null);

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  bool _obscure = true;
  String? _error;
  bool _biometricAvailable = false;
  bool _unlocking = false;

  @override
  void initState() {
    super.initState();
    // O pedido automático de biometria saiu daqui para a `UnlockScreen`: quem
    // chega ao login com a sessão bloqueada escolheu a senha, e abrir a
    // digital de novo por cima seria desfazer a escolha.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final available =
          await ref.read(authControllerProvider.notifier).biometricsAvailable;
      if (!mounted) return;
      setState(() => _biometricAvailable = available);
    });
  }

  Future<void> _unlock() async {
    if (_unlocking) return;
    ref.read(loginNoticeProvider.notifier).state = null;
    setState(() {
      _unlocking = true;
      _error = null;
    });
    final result =
        await ref.read(authControllerProvider.notifier).unlockWithBiometrics();
    if (mounted) {
      setState(() {
        _unlocking = false;
        _error = switch (result) {
          BiometricUnlock.success => null,
          BiometricUnlock.cancelled => null,
          BiometricUnlock.lockedOut => BiometricTexts.unlockLockedOut,
          BiometricUnlock.offline => BiometricTexts.unlockOffline,
          BiometricUnlock.expired => BiometricTexts.sessionExpired,
        };
      });
    }
  }

  Future<void> _offerBiometrics(AuthUser user) async {
    final auth = ref.read(authControllerProvider.notifier);
    TextInput.finishAutofillContext(shouldSave: true);
    if (!await auth.shouldOfferBiometrics(user) || !mounted) return;
    await auth.markBiometricOffer(user);
    if (!mounted) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(BiometricTexts.offerTitle),
        content: const Text(BiometricTexts.offerBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(BiometricTexts.offerDecline),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(BiometricTexts.offerAccept),
          ),
        ],
      ),
    );
    // Não confirmada ou bloqueada por tentativas conta como recusa: a pessoa
    // segue para o app e liga depois pelo Perfil.
    if (accepted == true) await auth.enableBiometricsFor(user);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    ref.read(loginNoticeProvider.notifier).state = null;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref.read(authControllerProvider.notifier).login(
            email: _email.text.trim(),
            password: _password.text,
            onAuthenticated: _offerBiometrics,
          );
      // A navegacao e feita pelo redirect do router ao mudar o estado de auth.
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error ?? ref.watch(loginNoticeProvider);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return FormScaffold(
      children: [
        const AuthHeader(title: 'Que bom te ver por aqui!'),
        AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppLabeledField(
                  label: 'E-mail',
                  child: TextFormField(
                    controller: _email,
                    decoration: const InputDecoration(
                      hintText: 'seu@email.com',
                      prefixIcon: Icon(AppIcons.envelope),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [
                      AutofillHints.username,
                      AutofillHints.email,
                    ],
                    textInputAction: TextInputAction.next,
                    enabled: !_loading,
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Informe um e-mail válido.'
                        : null,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppLabeledField(
                  label: 'Senha',
                  child: TextFormField(
                    controller: _password,
                    decoration: InputDecoration(
                      hintText: 'Sua senha',
                      prefixIcon: const Icon(AppIcons.lock),
                      suffixIcon: IconButton(
                        // Sem `tooltip` o leitor de tela anunciava só "botão":
                        // não dizia o que ele faz nem em que estado a senha está.
                        tooltip: _obscure ? 'Mostrar senha' : 'Ocultar senha',
                        icon: Icon(
                          _obscure ? AppIcons.eyeSlash : AppIcons.eye,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    obscureText: _obscure,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    enabled: !_loading,
                    onFieldSubmitted: (_) => _submit(),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Informe sua senha.' : null,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Colado à senha, que é onde se percebe o esquecimento.
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            style: authLinkStyle,
            onPressed: _loading
                ? null
                : () => context.push('/esqueci-senha', extra: _email.text),
            child: const Text('Esqueci minha senha'),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (error != null) FormErrorBanner(message: error),
        AuthSubmitButton(
          label: 'Entrar',
          loading: _loading,
          loadingLabel: 'Entrando',
          onPressed: _submit,
        ),
        if (_biometricAvailable &&
            ref.watch(authControllerProvider).status == AuthStatus.locked) ...[
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: TextButton.icon(
              style: authLinkStyle,
              onPressed: _unlocking ? null : _unlock,
              icon: const Icon(AppIcons.fingerprint, size: 19),
              label: const Text(BiometricTexts.unlockButton),
            ),
          ),
        ],
        AuthSwitchPrompt(
          question: 'Ainda não tem conta?',
          action: 'Cadastre-se',
          onPressed: _loading ? null : () => context.go('/cadastro'),
        ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: TextButton.icon(
            style: authLinkStyle.copyWith(
              foregroundColor: WidgetStatePropertyAll(muted),
            ),
            onPressed: () => context.push('/diagnostico'),
            icon: const Icon(AppIcons.question, size: 20),
            label: const Text('Problemas para conectar?'),
          ),
        ),
      ],
    );
  }
}
