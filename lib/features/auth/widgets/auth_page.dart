import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';

/// Connexion, inscription, mot de passe : un titre et un formulaire.
class AuthPage extends StatelessWidget {
  final String title;
  final String? message;
  final String back;
  final GlobalKey<FormState> form;
  final List<Widget> children;
  const AuthPage(
      {super.key,
      required this.title,
      this.message,
      required this.back,
      required this.form,
      required this.children});

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
          child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: AutofillGroup(
                  child: Form(
                      key: form,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                                alignment: Alignment.centerLeft,
                                child: Transform.translate(
                                    offset: const Offset(-12, 0),
                                    child: IconButton(
                                        tooltip: 'Retour',
                                        onPressed: () => context.go(back),
                                        icon: const Icon(LucideIcons.arrowLeft,
                                            color: AppColors.primaryDark)))),
                            const SizedBox(height: 16),
                            Semantics(
                                header: true,
                                child: Text(title,
                                    style: const TextStyle(
                                        fontSize: 34,
                                        height: 1.08,
                                        letterSpacing: -1.4,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primaryDark))),
                            if (message != null)
                              Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Text(message!,
                                      style: const TextStyle(
                                          fontSize: 16,
                                          height: 1.45,
                                          color: AppColors.textMedium))),
                            const SizedBox(height: 28),
                            ...children,
                          ]))))));
}
