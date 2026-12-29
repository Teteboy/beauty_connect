import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/ui.dart';

/// Faire vérifier son identité. L'état vient du serveur ; les pièces partent
/// dans un dossier privé et ne restent pas dans le téléphone.
class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});
  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  static const _pieces = [
    ('Pièce d’identité, recto', 'CNI ou passeport, entière et lisible', false),
    ('Pièce d’identité, verso', 'Pour une CNI', false),
    ('Votre visage', 'De face, à la lumière', true),
  ];
  final Map<int, File> _files = {};
  String? _status;
  String? _notes;
  bool _failed = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final v = (await ApiService.get('/verification/status'))['verification'];
      if (mounted) {
        setState(() {
          _failed = false;
          _status = v['status'] as String?;
          _notes = v['notes'] as String?;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _pick(int i) async {
    try {
      final image = await ImagePicker().pickImage(
          source: ImageSource.camera,
          preferredCameraDevice:
              _pieces[i].$3 ? CameraDevice.front : CameraDevice.rear,
          maxWidth: 2000,
          maxHeight: 2000,
          imageQuality: 88);
      if (image != null && mounted) {
        setState(() => _files[i] = File(image.path));
      }
    } catch (_) {
      if (mounted) {
        showNote(context,
            'Autorisez l’appareil photo dans les réglages du téléphone.',
            failed: true);
      }
    }
  }

  /// Le verso est facultatif : un passeport n'en a pas.
  bool get _ready => _files.containsKey(0) && _files.containsKey(2);

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      final names = <String>[];
      for (final i in _files.keys.toList()..sort()) {
        final answer = await ApiService.post('/verification/documents', {
          'imageBase64': base64Encode(await _files[i]!.readAsBytes()),
          'mimeType': _files[i]!.path.toLowerCase().endsWith('.png')
              ? 'image/png'
              : 'image/jpeg',
        });
        names.add(answer['document'] as String);
      }
      await ApiService.post('/verification', {'documents': names});
      if (!mounted) return;
      setState(() {
        _status = 'pending';
        _files.clear();
      });
    } catch (_) {
      if (mounted) {
        showNote(context, 'Rien n’a été envoyé. Vérifiez votre connexion.',
            failed: true);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verified = _status == 'approved' ||
        context.watch<AuthProvider>().user?.isVerified == true;
    final asking = !verified && (_status == 'none' || _status == 'rejected');
    return PageFrame(
        title: 'Vérification',
        fallback: '/profile',
        onRefresh: _load,
        action: asking
            ? CustomButton(
                text: 'Envoyer',
                isLoading: _sending,
                onPressed: _ready && !_sending ? _send : null)
            : null,
        children: [
          if (_failed && _status == null)
            EmptyView.failed(_load)
          else if (_status == null)
            const Skeleton(height: 110, count: 3)
          else if (verified)
            const EmptyView(
                title: 'Votre profil est vérifié',
                message: 'Les clients voient le badge à côté de votre nom.')
          else if (_status == 'pending')
            const EmptyView(
                title: 'Vos pièces sont en cours d’examen',
                message: 'La réponse arrivera dans vos notifications.')
          else ...[
            if (_status == 'rejected')
              Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Block(
                      attention: true,
                      child: Text(
                          _notes?.isNotEmpty == true
                              ? 'Dossier refusé : $_notes'
                              : 'Dossier refusé. Envoyez de nouvelles photos.',
                          style: const TextStyle(
                              fontSize: 16,
                              height: 1.45,
                              color: AppColors.textDark)))),
            const Text('Trois photos, et les clients savent que c’est vous.',
                style: TextStyle(
                    fontSize: 26,
                    height: 1.15,
                    letterSpacing: -0.9,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark)),
            const SizedBox(height: 20),
            for (var i = 0; i < _pieces.length; i++) _piece(i),
            const SizedBox(height: 8),
            const Text(
                'Seule l’équipe BeautyConnect voit ces photos. Elles n’apparaissent jamais sur votre page.',
                style: TextStyle(
                    fontSize: 15, height: 1.45, color: AppColors.textMedium)),
          ],
        ]);
  }

  Widget _piece(int i) {
    final (title, hint, _) = _pieces[i];
    final file = _files[i];
    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
            color: AppColors.navyBackground,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: _sending ? null : () => _pick(i),
                child: Row(children: [
                  SizedBox(
                      width: 96,
                      height: 88,
                      child: file == null
                          ? const Icon(LucideIcons.camera,
                              color: AppColors.primary)
                          : Image.file(file, fit: BoxFit.cover)),
                  Expanded(
                      child: Padding(
                          padding: const EdgeInsets.fromLTRB(4, 12, 14, 12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryDark)),
                                Text(file == null ? hint : 'Toucher pour refaire',
                                    style: const TextStyle(
                                        fontSize: 15,
                                        color: AppColors.textMedium)),
                              ]))),
                ]))));
  }
}
