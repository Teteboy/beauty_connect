import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/models/notification.dart';
import '../../../core/providers/notification_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/ui.dart';

/// Ce que la personne reçoit, et son historique.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});
  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<NotificationProvider>();
      provider.fetchSettings();
      provider.fetchNotifications();
    });
  }

  Future<void> _set(NotificationSettings settings) async {
    final ok =
        await context.read<NotificationProvider>().updateSettings(settings);
    if (!ok && mounted) {
      showNote(context, 'Le réglage n’a pas été enregistré.', failed: true);
    }
  }

  Future<void> _clear() async {
    final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Supprimer toutes les notifications ?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Garder')),
                  TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Supprimer',
                          style: TextStyle(color: AppColors.error))),
                ]));
    if (sure != true || !mounted) return;
    final provider = context.read<NotificationProvider>();
    for (final n in List.of(provider.notifications)) {
      await provider.deleteNotification(n.id);
    }
    if (!mounted) return;
    final left = provider.notifications.length;
    showNote(
        context,
        left == 0
            ? 'Notifications supprimées.'
            : '$left notifications n’ont pas été supprimées.',
        failed: left > 0);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final s = provider.settings;
    return PageFrame(title: 'Notifications', fallback: '/profile', children: [
      _switch('Rendez-vous', 'Demandes, confirmations, annulations',
          s.bookingNotifications,
          (v) => _set(s.copyWith(bookingNotifications: v))),
      _switch('Messages', 'Quand quelqu’un vous écrit', s.messageNotifications,
          (v) => _set(s.copyWith(messageNotifications: v))),
      _switch('Rappels', 'Avant un rendez-vous', s.reminderNotifications,
          (v) => _set(s.copyWith(reminderNotifications: v))),
      _switch('Nouveautés', 'Les nouvelles de BeautyConnect',
          s.marketingNotifications,
          (v) => _set(s.copyWith(marketingNotifications: v))),
      const Heading('Historique'),
      CustomButton(
          text: 'Tout supprimer',
          isDestructive: true,
          onPressed: provider.notifications.isEmpty ? null : _clear),
    ]);
  }

  Widget _switch(String title, String hint, bool value,
          ValueChanged<bool> onChanged) =>
      SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          title: Text(title,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark)),
          subtitle: Text(hint,
              style:
                  const TextStyle(fontSize: 15, color: AppColors.textMedium)),
          value: value,
          activeTrackColor: AppColors.primary,
          onChanged: onChanged);
}
