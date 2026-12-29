import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/custom_text_field.dart';
import '../../../core/widgets/ui.dart';
import '../widgets/auth_page.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendEmail() async {
    if (!_emailSent && !(_formKey.currentState?.validate() ?? false)) return;
    final authProvider = context.read<AuthProvider>();
    final success =
        await authProvider.forgotPassword(_emailController.text.trim());
    if (!mounted) return;
    if (success) {
      setState(() => _emailSent = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(authProvider.error ??
              'Impossible d’envoyer le lien. Veuillez réessayer.'),
          backgroundColor: AppColors.error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    return AuthPage(
        title: _emailSent ? 'Consultez vos e-mails' : 'Mot de passe oublié',
        message: _emailSent
            ? 'Si un compte existe pour ${_emailController.text.trim()}, un lien vient d’y être envoyé.'
            : 'Nous vous envoyons un lien pour en choisir un autre.',
        back: '/login',
        form: _formKey,
        children: [
            if (!_emailSent) ...[
              CustomTextField(
                  controller: _emailController,
                  label: 'Adresse e-mail',
                  hintText: 'lea.mballa@gmail.com',
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value?.isEmpty ?? true)
                      return 'Veuillez saisir votre adresse e-mail.';
                    if (!RegExp(r'^\S+@\S+\.\S+').hasMatch(value!))
                      return 'Veuillez saisir une adresse e-mail valide.';
                    return null;
                  }),
              const SizedBox(height: 16),
            ],
            CustomButton(
                text: _emailSent
                    ? 'Renvoyer le lien'
                    : 'Envoyer le lien',
                isLoading: authProvider.isLoading,
                onPressed: _sendEmail),
            if (_emailSent) ...[
              const SizedBox(height: 16),
              const Block(
                  child: Text(
                      'Rien reçu ? Regardez dans les courriers indésirables.',
                      style: TextStyle(fontSize: 15, height: 1.4))),
              TextButton(
                  onPressed: () => context.go('/reset-password'),
                  child: const Text('J’ai reçu un code')),
              TextButton(
                  onPressed: () => setState(() => _emailSent = false),
                  child: const Text('Utiliser une autre adresse')),
            ],
        ]);
  }
}

/// Opened from the reset link with its token, or without one to type the code
/// received by e-mail.
class ResetPasswordScreen extends StatefulWidget {
  final String token;
  const ResetPasswordScreen({super.key, required this.token});
  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _codeController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.resetPassword(
        token: widget.token.trim().isNotEmpty
            ? widget.token
            : _codeController.text.trim(),
        newPassword: _passwordController.text);
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Votre mot de passe a été réinitialisé.')));
      context.go('/login');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(authProvider.error ??
              'La réinitialisation a échoué. Veuillez demander un nouveau lien.'),
          backgroundColor: AppColors.error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<AuthProvider>().isLoading;
    final validToken = widget.token.trim().isNotEmpty;
    return AuthPage(
        title: 'Nouveau mot de passe',
        message: 'Au moins 8 caractères, avec des lettres et des chiffres.',
        back: '/login',
        form: _formKey,
        children: [
            if (!validToken) ...[
              CustomTextField(
                  controller: _codeController,
                  label: 'Code reçu par e-mail',
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Veuillez saisir le code reçu par e-mail.'
                      : null),
              TextButton(
                  onPressed: () => context.go('/forgot-password'),
                  child: const Text('Demander un nouveau code')),
            ],
            CustomTextField(
                controller: _passwordController,
                label: 'Nouveau mot de passe',
                obscureText: _obscurePassword,
                suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Afficher le mot de passe'
                        : 'Masquer le mot de passe',
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                        _obscurePassword
                            ? LucideIcons.eyeOff
                            : LucideIcons.eye,
                        size: 20)),
                validator: (value) => value == null ||
                        value.length < 8 ||
                        !RegExp(r'[a-zA-Z]').hasMatch(value) ||
                        !RegExp(r'[0-9]').hasMatch(value)
                    ? 'Au moins 8 caractères, avec lettres et chiffres.'
                    : null),
            const SizedBox(height: 20),
            CustomTextField(
                controller: _confirmController,
                label: 'Confirmer le mot de passe',
                obscureText: _obscureConfirm,
                suffixIcon: IconButton(
                    tooltip: _obscureConfirm
                        ? 'Afficher la confirmation'
                        : 'Masquer la confirmation',
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                    icon: Icon(
                        _obscureConfirm
                            ? LucideIcons.eyeOff
                            : LucideIcons.eye,
                        size: 20)),
                validator: (value) => value != _passwordController.text ||
                        (value?.isEmpty ?? true)
                    ? 'Les mots de passe ne correspondent pas.'
                    : null),
            const SizedBox(height: 24),
            CustomButton(
                text: 'Enregistrer',
                isLoading: loading,
                onPressed: _reset),
        ]);
  }
}
