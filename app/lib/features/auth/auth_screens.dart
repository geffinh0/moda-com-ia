import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/components/cutting_table.dart';
import '../../design/tokens.dart';

/// Explains the value before asking for any personal data.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: Space.screen,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: Space.xl),
                      // The promise written on the cutting table.
                      ClipRRect(
                        borderRadius: const BorderRadius.all(Radii.lg),
                        child: Stack(
                          children: [
                            const Positioned.fill(child: TableSurface()),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(Space.xl, Space.xl, Space.xl, Space.xxl),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Eyebrow('Seu stylist pessoal'),
                                  const SizedBox(height: Space.md),
                                  Semantics(
                                    header: true,
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(text: 'Vista-se melhor com o que você ', style: display(40, height: 1.08)),
                                          TextSpan(text: 'já tem', style: display(40, italic: true, color: AppColors.accent, height: 1.08)),
                                          TextSpan(text: '.', style: display(40, height: 1.08)),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: Space.md),
                                  Text('E compre com mais segurança quando precisar.', style: t.bodyLarge),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.xl),
                      const _Value('Um look por dia', 'Montado com as suas peças, a ocasião e o clima, e explicado.'),
                      const _Value('Guarda-roupa digital', 'Fotografe ou cadastre à mão. Você confirma tudo que a IA sugerir.'),
                      const _Value('Tamanho com evidência', 'Só sugerimos tamanho quando há tabela da marca, e dizemos a fonte.'),
                      const _Value('Privacidade primeiro', 'Medidas e fotos são opcionais. Exporte ou apague tudo quando quiser.'),
                      const SizedBox(height: Space.xxl),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(onPressed: () => context.go('/bem-vindo/criar-conta'), child: const Text('Começar')),
                      ),
                      const SizedBox(height: Space.sm),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(onPressed: () => context.go('/bem-vindo/entrar'), child: const Text('Já tenho conta')),
                      ),
                      const SizedBox(height: Space.xxl),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Value extends StatelessWidget {
  const _Value(this.title, this.text);
  final String title, text;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: Space.md),
    decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: display(20, italic: true)),
        const SizedBox(height: 2),
        Text(text, style: ui(14, color: AppColors.inkMuted, height: 1.4)),
      ],
    ),
  );
}

class AuthFormScreen extends ConsumerStatefulWidget {
  const AuthFormScreen({super.key, required this.register});
  final bool register;
  @override
  ConsumerState<AuthFormScreen> createState() => _AuthFormState();
}

class _AuthFormState extends ConsumerState<AuthFormScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _accept = false, _busy = false, _obscure = true;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (widget.register && !_accept) {
      setState(() => _error = 'Para continuar, aceite os termos e a política de privacidade.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final s = ref.read(sessionProvider.notifier);
      widget.register
          ? await s.register(_email.text.trim(), _password.text, _name.text)
          : await s.login(_email.text.trim(), _password.text);
    } catch (e) {
      setState(() => _error = ApiClient.toApiException(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reg = widget.register;
    return Scaffold(
      appBar: AppBar(leading: BackButton(onPressed: () => context.go('/bem-vindo'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: _form,
              child: AutofillGroup(
                child: ListView(
                  padding: Space.screen,
                  children: [
                    Text(reg ? 'Criar conta' : 'Bem-vindo(a) de volta', style: Theme.of(context).textTheme.displaySmall),
                    const SizedBox(height: Space.sm),
                    Text(
                      reg
                          ? 'Só o e-mail e uma senha. O resto é opcional e você pode completar depois.'
                          : 'Entre para ver seu guarda-roupa e o look de hoje.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: Space.xl),
                    if (reg) ...[
                      TextFormField(
                        controller: _name,
                        decoration: const InputDecoration(labelText: 'Como prefere ser chamado(a)? (opcional)'),
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.nickname],
                      ),
                      const SizedBox(height: Space.md),
                    ],
                    TextFormField(
                      controller: _email,
                      decoration: const InputDecoration(labelText: 'E-mail'),
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      validator: (v) => (v == null || !v.contains('@') || !v.contains('.')) ? 'Informe um e-mail válido.' : null,
                    ),
                    const SizedBox(height: Space.md),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: 'Senha',
                        helperText: reg ? 'Mínimo de 10 caracteres, com letra maiúscula e número.' : null,
                        helperMaxLines: 2,
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'Mostrar senha' : 'Ocultar senha',
                          icon: Icon(_obscure ? LucideIcons.eye : LucideIcons.eyeOff),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      autofillHints: [reg ? AutofillHints.newPassword : AutofillHints.password],
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Informe a senha.';
                        if (reg && (v.length < 10 || v.toLowerCase() == v || !v.contains(RegExp(r'\d')))) {
                          return 'Use 10+ caracteres, com maiúscula e número.';
                        }
                        return null;
                      },
                    ),
                    if (reg) ...[
                      const SizedBox(height: Space.md),
                      CheckboxListTile(
                        value: _accept,
                        onChanged: (v) => setState(() => _accept = v ?? false),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        title: Text('Li e aceito os Termos de Uso e a Política de Privacidade.', style: ui(14, color: AppColors.ink)),
                        subtitle: Text(
                          'Fotos, medidas e IA têm consentimentos separados, pedidos só quando você usar esses recursos.',
                          style: ui(13, color: AppColors.inkMuted),
                        ),
                      ),
                    ],
                    if (_error != null) ...[const SizedBox(height: Space.md), Notice(_error!, kind: NoticeKind.error)],
                    const SizedBox(height: Space.xl),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onAccent))
                          : Text(reg ? 'Criar conta' : 'Entrar'),
                    ),
                    TextButton(
                      onPressed: () => context.go(reg ? '/bem-vindo/entrar' : '/bem-vindo/criar-conta'),
                      child: Text(reg ? 'Já tenho conta' : 'Criar uma conta'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
