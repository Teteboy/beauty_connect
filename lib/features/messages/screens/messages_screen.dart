import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/conversation.dart';
import '../../../core/providers/message_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/segments.dart';
import '../../../core/widgets/ui.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});
  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.read<MessageProvider>().fetchConversations());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessageProvider>();
    final all = provider.conversations;
    final words = _search.text.trim().toLowerCase();
    final shown = all
        .where((c) => c.user.fullName.toLowerCase().contains(words))
        .toList();
    return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
            child: RefreshIndicator(
                onRefresh: provider.fetchConversations,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      PageTitle('Messages',
                          action: IconButton(
                              tooltip: 'Nouveau message',
                              onPressed: () => context.go('/users'),
                              icon: const Icon(LucideIcons.squarePen,
                                  color: AppColors.primaryDark))),
                      if (all.length > 5)
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                            child: SearchField(
                                controller: _search,
                                hintText: 'Rechercher une personne',
                                showFilterButton: false,
                                onChanged: (_) => setState(() {}))),
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: provider.isLoading && all.isEmpty
                              ? const Skeleton(height: 72, count: 5)
                              : provider.error != null && all.isEmpty
                                  ? EmptyView.failed(
                                      provider.fetchConversations)
                                  : shown.isEmpty
                                      ? EmptyView(
                                          title: words.isEmpty
                                              ? 'Aucun message'
                                              : 'Personne à ce nom',
                                          message: words.isEmpty
                                              ? 'Écrivez à un prestataire depuis sa page.'
                                              : null)
                                      : Column(children: [
                                          for (final c in shown) _row(c)
                                        ])),
                    ]))));
  }

  Widget _row(Conversation c) {
    final unread = c.unreadCount > 0;
    final time = c.lastMessageTime?.toLocal();
    return InkWell(
        onTap: () async {
          await context.push('/chat/${c.user.id}');
          if (mounted) context.read<MessageProvider>().fetchConversations();
        },
        child: Container(
            padding: const EdgeInsets.symmetric(vertical: 13),
            decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider))),
            child: Row(children: [
              Face.of(c.user, radius: 28),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(children: [
                      Expanded(
                          child: Text(c.user.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark))),
                      if (time != null)
                        Text(_when(time),
                            style: const TextStyle(
                                fontSize: 14, color: AppColors.textMedium)),
                    ]),
                    const SizedBox(height: 3),
                    Row(children: [
                      Expanded(
                          child: Text(c.lastMessageContent ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: unread
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: unread
                                      ? AppColors.textDark
                                      : AppColors.textMedium))),
                      if (unread)
                        Badge(
                            backgroundColor: AppColors.action,
                            label: Text('${c.unreadCount}')),
                    ]),
                  ])),
            ])));
  }

  static String _when(DateTime t) {
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day)
        .difference(DateTime(t.year, t.month, t.day))
        .inDays;
    if (days == 0) return DateFormat('HH:mm').format(t);
    if (days == 1) return 'Hier';
    return DateFormat(days < 7 ? 'EEE' : 'd MMM', 'fr').format(t);
  }
}
