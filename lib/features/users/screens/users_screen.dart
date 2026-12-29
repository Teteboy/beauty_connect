import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/models/user.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/ui.dart';

/// Choisir à qui écrire.
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});
  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _search = TextEditingController();
  List<User>? _people;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final role = context.read<AuthProvider>().user?.isTechnician == true
        ? 'customer'
        : 'technician';
    try {
      final answer = await ApiService.get('/auth/users?role=$role');
      final people = (answer['users'] as List? ?? [])
          .map((u) => User.fromJson(u as Map<String, dynamic>))
          .toList();
      if (mounted) {
        setState(() {
          _people = people;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = _search.text.trim().toLowerCase();
    final shown = _people?.where((u) => [u.fullName, u.location, u.specialty]
        .whereType<String>()
        .any((v) => v.toLowerCase().contains(words)));
    return PageFrame(
        title: 'Nouveau message',
        fallback: '/messages',
        onRefresh: _load,
        children: [
          SearchField(
              controller: _search,
              hintText: 'Nom, quartier, spécialité',
              showFilterButton: false,
              onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
          if (_failed && _people == null)
            EmptyView.failed(_load)
          else if (shown == null)
            const Skeleton(height: 68, count: 5)
          else if (shown.isEmpty)
            const EmptyView(title: 'Personne à ce nom'),
          for (final u in shown ?? const <User>[])
            InkWell(
                onTap: () => context.pushReplacement('/chat/${u.id}'),
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(children: [
                      Face.of(u, radius: 27),
                      const SizedBox(width: 14),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(u.fullName,
                                style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textDark)),
                            Text(
                                [u.specialty, u.location]
                                    .whereType<String>()
                                    .where((v) => v.isNotEmpty)
                                    .join(', '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 15,
                                    color: AppColors.textMedium)),
                          ])),
                    ]))),
        ]);
  }
}
