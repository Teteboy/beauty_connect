import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/favorites_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/custom_text_field.dart';
import '../widgets/auth_page.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );
    if (!mounted) return;
    if (success) {
      context.read<FavoritesProvider>().reset();
      context.read<FavoritesProvider>().load();
      context.go('/home');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(authProvider.error ?? 'La connexion a échoué.'),
        backgroundColor: AppColors.error,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    return AuthPage(
        title: 'Bon retour',
        back: '/role-selection',
        photo: 'together',
        form: _formKey,
        children: [
            CustomTextField(
                controller: _emailController,
                label: 'Adresse e-mail',
                hintText: 'lea.mballa@gmail.com',
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                validator: (value) {
                  if (value?.isEmpty ?? true)
                    return 'Veuillez saisir votre adresse e-mail.';
                  if (!RegExp(r'^\S+@\S+\.\S+').hasMatch(value!))
                    return 'Veuillez saisir une adresse e-mail valide.';
                  return null;
                }),
            const SizedBox(height: 20),
            CustomTextField(
                controller: _passwordController,
                label: 'Mot de passe',
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                obscureText: _obscurePassword,
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? 'Afficher le mot de passe'
                      : 'Masquer le mot de passe',
                  icon: Icon(
                      _obscurePassword
                          ? LucideIcons.eyeOff
                          : LucideIcons.eye,
                      size: 20,
                      color: AppColors.textLight),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
                validator: (value) {
                  if (value?.isEmpty ?? true)
                    return 'Veuillez saisir votre mot de passe.';
                  if (value!.length < 6)
                    return 'Le mot de passe doit contenir au moins 6 caractères.';
                  return null;
                }),
            Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: () => context.go('/forgot-password'),
                    child: const Text('Mot de passe oublié ?'))),
            const SizedBox(height: 8),
            CustomButton(
                text: 'Se connecter',
                isLoading: authProvider.isLoading,
                onPressed: _login),
            const SizedBox(height: 12),
            TextButton(
                onPressed: () => context.go('/role-selection'),
                child: const Text('Créer un compte')),
        ]);
  }
}
