import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_labeled_field.dart';
import '../../../shared/widgets/form_scaffold.dart';
import '../../../shared/widgets/open_link.dart';
import '../application/auth_controller.dart';
import 'auth_form_parts.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref.read(authControllerProvider.notifier).register(
            name: _name.text.trim(),
            email: _email.text.trim(),
            password: _password.text,
          );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormScaffold(
      children: [
        const AuthHeader(
          title: 'Criar conta',
          subtitle: 'Leva menos de um minuto.',
        ),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppLabeledField(
                label: 'Nome',
                child: TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(
                    hintText: 'Seu nome',
                    prefixIcon: Icon(AppIcons.user),
                  ),
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  textInputAction: TextInputAction.next,
                  enabled: !_loading,
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'Informe seu nome.'
                      : null,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppLabeledField(
                label: 'E-mail',
                child: TextFormField(
                  controller: _email,
                  decoration: const InputDecoration(
                    hintText: 'seu@email.com',
                    prefixIcon: Icon(AppIcons.envelope),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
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
                    hintText: 'Ao menos 8 caracteres',
                    prefixIcon: const Icon(AppIcons.lock),
                    // Com descrição, como no login: sem ela o leitor de tela
                    // anunciava só "botão".
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'Mostrar senha' : 'Ocultar senha',
                      icon: Icon(
                        _obscure ? AppIcons.eyeSlash : AppIcons.eye,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  enabled: !_loading,
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) => (v == null || v.length < 8)
                      ? 'A senha precisa ter ao menos 8 caracteres.'
                      : null,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              // Caixa, e não aviso: a LGPD (art. 11, I) pede consentimento
              // específico e destacado para dado sensível. A API grava quando.
              FormField<bool>(
                initialValue: false,
                validator: (v) =>
                    v == true ? null : 'Marque para criar a conta.',
                builder: (field) => CheckboxListTile(
                  value: field.value,
                  onChanged: _loading
                      ? null
                      : (v) => field.didChange(v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  // O texto tem cinco linhas: a caixa no meio delas parecia
                  // solta.
                  titleAlignment: ListTileTitleAlignment.top,
                  title: const Text(
                    'Autorizo o Pauta a tratar os meus dados sensíveis: estar '
                    'numa equipe de louvor revela a minha fé, e o motivo de '
                    'uma ausência pode falar da minha saúde.',
                  ),
                  subtitle: field.errorText == null
                      ? null
                      : Text(
                          field.errorText!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (_error != null) FormErrorBanner(message: _error!),
        AuthSubmitButton(
          label: 'Criar conta',
          loading: _loading,
          loadingLabel: 'Criando sua conta',
          onPressed: _submit,
        ),
        const SizedBox(height: AppSpacing.md),
        // Termos e política continuam como aviso: o aceite deles é criar a
        // conta. Só o dado sensível pede a caixa acima.
        Text(
          'Ao criar a conta, você concorda com os termos de uso e a política '
          'de privacidade do Pauta.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton(
              style: authLinkStyle,
              onPressed: () => openExternalLink(context, AppConfig.termsUrl),
              child: const Text('Termos de uso'),
            ),
            TextButton(
              style: authLinkStyle,
              onPressed: () => openExternalLink(context, AppConfig.privacyUrl),
              child: const Text('Política de privacidade'),
            ),
          ],
        ),
        AuthSwitchPrompt(
          question: 'Já tem conta?',
          action: 'Entrar',
          onPressed: _loading ? null : () => context.go('/login'),
        ),
      ],
    );
  }
}
