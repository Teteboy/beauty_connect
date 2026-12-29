import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/message.dart';
import '../../../core/models/user.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/message_provider.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/navigation.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/ui.dart';

/// Une conversation.
class ChatScreen extends StatefulWidget {
  final String userId;
  const ChatScreen({super.key, required this.userId});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  User? _other;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final provider = context.read<MessageProvider>();
    // ne pas montrer un instant la conversation précédente
    provider.clearMessages();
    _other = provider.conversations
        .where((c) => '${c.user.id}' == widget.userId)
        .firstOrNull
        ?.user;
    provider
        .fetchMessages(widget.userId)
        .then((_) => provider.markAsRead(widget.userId));
    if (_other != null) return;
    try {
      final user = User.fromJson(await ApiService.get(
          '/auth/users/${widget.userId}') as Map<String, dynamic>);
      if (mounted) setState(() => _other = user);
    } catch (_) {
      // les messages restent lisibles sans le nom
    }
  }

  Future<void> _send() async {
    final content = _text.text.trim();
    if (content.isEmpty || _sending) return;
    setState(() => _sending = true);
    final ok = await context
        .read<MessageProvider>()
        .sendMessage(receiverId: widget.userId, content: content);
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) {
      _text.clear();
    } else {
      showNote(context, 'Message non envoyé. Il est resté dans le champ.',
          failed: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessageProvider>();
    final me = context.read<AuthProvider>().user?.id;
    final messages = provider.messages;
    return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
            titleSpacing: 0,
            leading: IconButton(
                tooltip: 'Retour',
                onPressed: () => safePop(context, fallback: '/messages'),
                icon: const Icon(LucideIcons.arrowLeft)),
            title: Row(children: [
              Face.of(_other, radius: 19),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(_other?.fullName ?? '',
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 12),
            ])),
        body: Column(children: [
          Expanded(
              child: provider.isLoading && messages.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: Skeleton(height: 56, count: 4))
                  : messages.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                              provider.error != null
                                  ? EmptyView.failed(_load)
                                  : const EmptyView(
                                      title: 'Dites bonjour',
                                      message:
                                          'Une question sur la prestation, le lieu, le matériel ?')
                            ])
                      : ListView.builder(
                          // le dernier message est toujours en bas, visible
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                          itemCount: messages.length,
                          itemBuilder: (context, i) => _bubble(
                              messages, messages.length - 1 - i, me))),
          _composer(),
        ]));
  }

  Widget _bubble(List<Message> messages, int i, int? me) {
    final m = messages[i];
    final mine = m.senderId == me;
    final at = m.timestamp.toLocal();
    final before = i == 0 ? null : messages[i - 1].timestamp.toLocal();
    final newDay = before == null || !DateUtils.isSameDay(before, at);
    final lastMine = mine && i == messages.length - 1;
    return Column(
        crossAxisAlignment:
            mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (newDay)
            Center(
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(whenIs(at).split(' à ').first,
                        style: const TextStyle(
                            fontSize: 14, color: AppColors.textMedium)))),
          Container(
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.78),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                  color: mine ? AppColors.primary : AppColors.navyBackground,
                  borderRadius: BorderRadius.circular(20).copyWith(
                      bottomRight: mine ? const Radius.circular(5) : null,
                      bottomLeft: mine ? null : const Radius.circular(5))),
              child: Text(m.content,
                  style: TextStyle(
                      fontSize: 16,
                      height: 1.4,
                      color: mine ? Colors.white : AppColors.textDark))),
          Padding(
              padding: const EdgeInsets.fromLTRB(6, 3, 6, 10),
              child: Text(
                  '${DateFormat('HH:mm').format(at)}${lastMine && m.isRead ? ', lu' : ''}',
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.textMedium))),
        ]);
  }

  Widget _composer() => DecoratedBox(
      decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider))),
      child: SafeArea(
          top: false,
          child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                    child: TextField(
                        controller: _text,
                        minLines: 1,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        style: const TextStyle(fontSize: 16),
                        decoration: InputDecoration(
                            hintText: 'Votre message',
                            filled: true,
                            fillColor: AppColors.navyBackground,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 13)))),
                const SizedBox(width: 8),
                IconButton.filled(
                    tooltip: 'Envoyer',
                    style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size(48, 48)),
                    onPressed: _sending ? null : _send,
                    icon: const Icon(LucideIcons.send, color: Colors.white)),
              ]))));
}
