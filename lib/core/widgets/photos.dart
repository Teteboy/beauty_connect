import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../models/service.dart';
import '../models/user.dart';
import '../theme/app_colors.dart';

/// Photo envoyée par une personne. Sans photo, un mot sur fond uni : jamais une
/// image d'illustration, qui laisserait croire que c'est son travail.
class Photo extends StatelessWidget {
  final String? url;
  final String label;
  final double? width;
  final double? height;
  final double radius;
  const Photo(this.url,
      {super.key,
      required this.label,
      this.width,
      this.height,
      this.radius = 16});

  /// La photo de la prestation, sinon celle du prestataire.
  static String? of(Service service) =>
      service.imageUrl?.isNotEmpty == true
          ? service.imageUrl
          : service.images
                  .map((i) => i.imageUrl)
                  .where((u) => u.isNotEmpty)
                  .firstOrNull ??
              service.technician?.profileImage;

  @override
  Widget build(BuildContext context) {
    final link = url;
    return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
            width: width,
            height: height,
            child: link == null || link.isEmpty
                ? _word()
                : LayoutBuilder(builder: (context, box) {
                    // décoder à la taille affichée : les photos de téléphone sont énormes
                    final wide = box.maxWidth.isFinite ? box.maxWidth : 400.0;
                    final pixels =
                        (wide * MediaQuery.devicePixelRatioOf(context) * 1.3)
                            .round();
                    return CachedNetworkImage(
                        imageUrl: link,
                        memCacheWidth: pixels.clamp(100, 1600).toInt(),
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        placeholder: (_, __) =>
                            const ColoredBox(color: AppColors.navyBackground),
                        errorWidget: (_, __, ___) => _word());
                  })));
  }

  Widget _word() => Container(
      color: AppColors.primary,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(10),
      child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 24,
                  letterSpacing: -0.7,
                  fontWeight: FontWeight.w800,
                  color: Colors.white))));
}

/// Visage d'une personne, ou ses initiales.
class Face extends StatelessWidget {
  final String? url;
  final String initials;
  final double radius;
  const Face({super.key, this.url, required this.initials, this.radius = 26});

  Face.of(User? user, {super.key, this.radius = 26})
      : url = user?.profileImage,
        initials = user?.initials ?? '';

  @override
  Widget build(BuildContext context) => CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.navyBackground,
      foregroundImage: url?.isNotEmpty == true
          ? CachedNetworkImageProvider(url!,
              maxWidth: (radius * 6).round(), maxHeight: (radius * 6).round())
          : null,
      // une photo introuvable laisse voir les initiales
      onForegroundImageError: url?.isNotEmpty == true ? (_, __) {} : null,
      child: initials.trim().isEmpty
          ? Icon(Icons.person, size: radius * 1.2, color: AppColors.primary)
          : Text(initials,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
              fontSize: radius * 0.68,
              letterSpacing: -0.5,
              fontWeight: FontWeight.w700,
              color: AppColors.primary)));
}

/// Sa propre photo, ou ses initiales en attendant, qui mène au profil.
class MyFace extends StatelessWidget {
  final User? user;
  const MyFace(this.user, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      label: 'Mon profil',
      excludeSemantics: true,
      child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => context.go('/profile'),
          child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primary, width: 2)),
              child: Face.of(user, radius: 22))));
}

/// Les photos en plein écran, qu'on fait glisser et agrandit.
void showPhotos(BuildContext context, List<String> photos, int first) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                leading: IconButton(
                    tooltip: 'Fermer',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close))),
            body: PageView.builder(
                controller: PageController(initialPage: first),
                itemCount: photos.length,
                itemBuilder: (_, i) => InteractiveViewer(
                    maxScale: 4,
                    child: CachedNetworkImage(
                        imageUrl: photos[i],
                        fit: BoxFit.contain,
                        errorWidget: (_, __, ___) => const Center(
                            child: Text('Photo indisponible',
                                style: TextStyle(color: Colors.white)))))))));
