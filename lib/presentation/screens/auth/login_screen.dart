import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/app_strings.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_event.dart';
import '../../blocs/auth/auth_state.dart';
import '../../widgets/aduinola/ui.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  /// SharedPreferences key holding the remembered email/username.
  static const rememberedLoginKey = 'login.remembered';

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _passFocus = FocusNode();
  bool _obscure = true;
  bool _remember = false;

  @override
  void initState() {
    super.initState();
    _loadRemembered();
  }

  Future<void> _loadRemembered() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(LoginScreen.rememberedLoginKey);
    if (!mounted || saved == null) return;
    setState(() {
      _remember = true;
      if (_emailCtrl.text.isEmpty) _emailCtrl.text = saved;
    });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;
    final login = _emailCtrl.text.trim();
    // Only the email/username is remembered — never the password.
    final prefs = await SharedPreferences.getInstance();
    if (_remember) {
      await prefs.setString(LoginScreen.rememberedLoginKey, login);
    } else {
      await prefs.remove(LoginScreen.rememberedLoginKey);
    }
    if (!mounted) return;
    context.read<AuthBloc>().add(
      AuthLoginRequested(email: login, password: _passCtrl.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GradientScaffold(
      body: BlocConsumer<AuthBloc, AuthState>(
        listenWhen: (p, c) => p.errorMessage != c.errorMessage,
        listener: (context, state) {
          if (state.status == AuthStatus.error && state.errorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: cs.error,
              ),
            );
          }
        },
        builder: (context, state) {
          final loading = state.status == AuthStatus.loading;
          // A phone card centred in 1440x900 left the whole window doing
          // nothing. On a desktop the brand panel takes one side and the form
          // the other, which is what the web till and the business admin
          // sign-in already do — three products, one front door.
          final wide = MediaQuery.sizeOf(context).width >= 1000;

          final card = ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            // White rounded card on the gradient, as in the design.
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 32, 22, 24),
                child: Form(
                  key: _formKey,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _form(loading, showWordmark: !wide),
                    ),
                  ),
                ),
              ),
            ),
          );

          if (!wide) {
            return SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                  child: card,
                ),
              ),
            );
          }

          return SafeArea(
            child: Row(
              children: [
                Expanded(child: _BrandPanel()),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(32, 32, 48, 32),
                      child: card,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _form(bool loading, {bool showWordmark = true}) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return [
      // On a wide window the mark is already on the panel beside this, so the
      // form does not repeat it.
      if (showWordmark) ...[
        const Center(child: BrandWordmark(height: 48)),
        const SizedBox(height: 28),
      ],
      Text(
        context.tr('auth.welcome'),
        textAlign: TextAlign.center,
        style: theme.textTheme.headlineMedium,
      ),
      // Beside the brand panel this line is already on screen; saying it twice
      // on one page makes both copies weaker.
      if (showWordmark) ...[
        const SizedBox(height: 6),
        Text(
          context.tr('auth.subtitle'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
      ],
      const SizedBox(height: 28),
      _label(context.tr('auth.login_field')),
      TextFormField(
        key: const ValueKey('login-field'),
        controller: _emailCtrl,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.username, AutofillHints.email],
        onFieldSubmitted: (_) => _passFocus.requestFocus(),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.person_outline_rounded),
        ),
        validator: (v) => v == null || v.trim().isEmpty
            ? context.tr('auth.login_field')
            : null,
      ),
      const SizedBox(height: 14),
      _label(context.tr('auth.password')),
      TextFormField(
        key: const ValueKey('password-field'),
        controller: _passCtrl,
        focusNode: _passFocus,
        obscureText: _obscure,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.password],
        onFieldSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.lock_outline_rounded),
          suffixIcon: IconButton(
            tooltip: _obscure ? 'Show password' : 'Hide password',
            icon: Icon(
              _obscure
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
        validator: (v) =>
            v == null || v.isEmpty ? context.tr('auth.password') : null,
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          Checkbox(
            value: _remember,
            onChanged: (v) => setState(() => _remember = v ?? false),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => _remember = !_remember),
            child: Text(context.tr('auth.remember_me')),
          ),
          const Spacer(),
          TextButton(
            onPressed: () => context.push('/forgot-password'),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            child: Text(context.tr('auth.forgot')),
          ),
        ],
      ),
      const SizedBox(height: 18),
      FilledButton(
        onPressed: loading ? null : _submit,
        child: loading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Text(context.tr('auth.sign_in')),
      ),
      const SizedBox(height: 32),
      Center(
        child: Text(
          'Aduinola POS',
          style: theme.textTheme.bodySmall?.copyWith(letterSpacing: 0.5),
        ),
      ),
    ];
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

/// The left half of the desktop sign-in: who this is and what it does.
class _BrandPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final facts = context
        .tr('auth.facts')
        .split(' \u00B7 ')
        .where((f) => f.trim().isNotEmpty)
        .toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 48, 32, 48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrandWordmark(height: 44),
          const SizedBox(height: 32),
          Text(
            context.tr('auth.subtitle'),
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 24),
          for (final fact in facts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                fact,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
