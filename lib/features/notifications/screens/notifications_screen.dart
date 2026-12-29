import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/notification.dart';
import '../../../core/providers/notification_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/ui.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.read<NotificationProvider>().fetchNotifications());
  }

  void _open(AppNotification n) {
    if (!n.isRead) context.read<NotificationProvider>().markAsRead(n.id);
    if (n.relatedId == null) return;
    final path = switch (n.type) {
      'booking' => '/booking-detail/${n.relatedId}',
      'message' => '/chat/${n.relatedId}',
      'service' => '/service/${n.relatedId}',
      _ => null,
    };
    if (path != null) context.push(path);
  }

  static String _period(DateTime at) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = at.toLocal();
    if (!day.isBefore(today)) return 'Aujourd’hui';
    return day.isAfter(today.subtract(const Duration(days: 7)))
        ? 'Cette semaine'
        : 'Plus ancien';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final all = provider.notifications;
    final rows = <Widget>[];
    String? period;
    for (final n in all) {
      final p = _period(n.createdAt);
      if (p != period) rows.add(Heading(p));
      period = p;
      rows.add(_row(n));
    }
    return PageFrame(
        title: 'Notifications',
        onRefresh: provider.fetchNotifications,
        children: [
          if (provider.unreadCount > 0)
            Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: provider.markAllAsRead,
                    child: const Text('Tout marquer comme lu'))),
          if (provider.isLoading && all.isEmpty)
            const Skeleton(height: 76, count: 5)
          else if (all.isEmpty)
            const EmptyView(
                title: 'Rien de nouveau',
                message:
                    'Vos rendez-vous, paiements et messages s’afficheront ici.'),
          ...rows,
        ]);
  }

  Widget _row(AppNotification n) => Dismissible(
      key: Key(n.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) =>
          context.read<NotificationProvider>().deleteNotification(n.id),
      background: Container(
          color: AppColors.error,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          child: const Icon(LucideIcons.trash,
              color: Colors.white, semanticLabel: 'Supprimer')),
      child: InkWell(
          onTap: () => _open(n),
          child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: const BoxDecoration(
                  border:
                      Border(bottom: BorderSide(color: AppColors.divider))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                        switch (n.type) {
                          'booking' => LucideIcons.calendar,
                          'message' => LucideIcons.messageCircle,
                          'payment' => LucideIcons.wallet,
                          'review' => LucideIcons.star,
                          _ => LucideIcons.bell,
                        },
                        size: 21,
                        color: AppColors.primary)),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(n.title,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight:
                                  n.isRead ? FontWeight.w500 : FontWeight.w700,
                              color: AppColors.textDark)),
                      const SizedBox(height: 3),
                      Text(n.message,
                          style: const TextStyle(
                              fontSize: 15,
                              height: 1.4,
                              color: AppColors.textMedium)),
                      const SizedBox(height: 3),
                      Text(n.timeAgo,
                          style: const TextStyle(
                              fontSize: 14, color: AppColors.textMedium)),
                    ])),
                if (!n.isRead)
                  Padding(
                      padding: const EdgeInsets.only(left: 10, top: 7),
                      child: Semantics(
                          label: 'Non lue',
                          child: const CircleAvatar(
                              radius: 5, backgroundColor: AppColors.accent))),
              ]))));
}
