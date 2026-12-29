import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/service_image.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/navigation.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/custom_text_field.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/ui.dart';
import '../widgets/service_card.dart';

/// Ajouter une prestation, ou la modifier. Une prestation se publie avec une
/// vraie photo du travail.
class ServiceFormScreen extends StatefulWidget {
  final String? serviceId;
  const ServiceFormScreen({super.key, this.serviceId});
  @override
  State<ServiceFormScreen> createState() => _ServiceFormScreenState();
}

class _ServiceFormScreenState extends State<ServiceFormScreen> {
  static const _categories = [
    'Hair',
    'Barber',
    'Nails',
    'Makeup',
    'Skincare',
    'Massage',
    'Eyebrows',
    'Eyelashes',
    'Tattoo',
    'Other'
  ];
  static const _maxPhotos = 6;

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _minutes = TextEditingController(text: '30');
  String _category = 'Hair';
  bool _available = true;
  String? _cover;
  File? _newCover;
  List<ServiceImage> _more = [];
  bool _loading = false;
  bool _failed = false;
  bool _photoMissing = false;
  bool _adding = false;

  bool get _editing => widget.serviceId != null;

  @override
  void initState() {
    super.initState();
    if (_editing) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _price, _minutes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final s = await context
        .read<ServiceProvider>()
        .fetchServiceById(int.tryParse(widget.serviceId!) ?? 0);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = s == null;
      if (s == null) return;
      _name.text = s.name;
      _description.text = s.description;
      _price.text = s.price.toStringAsFixed(0);
      _minutes.text = '${s.durationMinutes}';
      _category = s.category;
      _available = s.isAvailable;
      _cover = s.imageUrl;
      _more = s.images;
    });
  }

  Future<File?> _pick() async {
    final source = await showModalBottomSheet<ImageSource>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: const Icon(LucideIcons.camera),
                  title: const Text('Prendre une photo'),
                  onTap: () => Navigator.pop(context, ImageSource.camera)),
              ListTile(
                  leading: const Icon(LucideIcons.image),
                  title: const Text('Choisir dans la galerie'),
                  onTap: () => Navigator.pop(context, ImageSource.gallery)),
            ])));
    if (source == null) return null;
    try {
      final image = await ImagePicker().pickImage(
          source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
      return image == null ? null : File(image.path);
    } catch (_) {
      if (mounted) {
        showNote(context,
            'Autorisez l’accès aux photos dans les réglages du téléphone.',
            failed: true);
      }
      return null;
    }
  }

  Future<void> _pickCover() async {
    final file = await _pick();
    if (file != null && mounted) {
      setState(() {
        _newCover = file;
        _photoMissing = false;
      });
    }
  }

  Future<void> _addPhoto() async {
    final file = await _pick();
    if (file == null || !mounted) return;
    final provider = context.read<ServiceProvider>();
    final id = int.parse(widget.serviceId!);
    setState(() => _adding = true);
    final ok = await provider.addServiceImage(id, file);
    final photos = ok ? await provider.fetchServiceImages(id) : _more;
    if (!mounted) return;
    setState(() {
      _adding = false;
      _more = photos;
    });
    if (!ok) showNote(context, 'La photo n’a pas été envoyée.', failed: true);
  }

  Future<void> _removePhoto(ServiceImage photo) async {
    final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Supprimer cette photo ?'),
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
    final ok = await context
        .read<ServiceProvider>()
        .deleteServiceImage(int.parse(widget.serviceId!), photo.id);
    if (!mounted) return;
    if (ok) {
      setState(() => _more = _more.where((p) => p.id != photo.id).toList());
    } else {
      showNote(context, 'La photo n’a pas été supprimée.', failed: true);
    }
  }

  Future<void> _save() async {
    final valid = _form.currentState!.validate();
    final missing = _newCover == null && _cover?.isNotEmpty != true;
    setState(() => _photoMissing = missing);
    if (!valid || missing) {
      showNote(
          context,
          missing
              ? 'Ajoutez une photo de votre travail.'
              : 'Vérifiez les champs signalés.',
          failed: true);
      return;
    }
    final provider = context.read<ServiceProvider>();
    final price = double.parse(_price.text.trim());
    final minutes = int.parse(_minutes.text.trim());
    final ok = _editing
        ? await provider.updateService(
            serviceId: widget.serviceId!,
            name: _name.text.trim(),
            description: _description.text.trim(),
            price: price,
            durationMinutes: minutes,
            category: _category,
            imageFile: _newCover,
            isAvailable: _available)
        : await provider.createService(
            name: _name.text.trim(),
            description: _description.text.trim(),
            price: price,
            durationMinutes: minutes,
            category: _category,
            imageFile: _newCover);
    if (!mounted) return;
    if (!ok) {
      showNote(context, 'Rien n’a été enregistré. Vérifiez votre connexion.',
          failed: true);
      return;
    }
    showNote(context,
        _editing ? 'Prestation enregistrée.' : 'Prestation publiée.');
    safePop(context, fallback: '/my-services');
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<ServiceProvider>().isLoading;
    final title = _editing ? 'Modifier la prestation' : 'Nouvelle prestation';
    if (_loading || _failed) {
      return PageFrame(title: title, fallback: '/my-services', children: [
        _failed ? EmptyView.failed(_load) : const Skeleton(height: 120, count: 4)
      ]);
    }
    return Form(
        key: _form,
        child: PageFrame(
            title: title,
            fallback: '/my-services',
            action: CustomButton(
                text: _editing ? 'Enregistrer' : 'Publier',
                isLoading: busy,
                onPressed: _save),
            children: [
              _coverPicker(),
              if (_editing) ...[
                const Heading('Autres photos'),
                _gallery(),
              ],
              const SizedBox(height: 24),
              CustomTextField(
                  controller: _name,
                  label: 'Nom',
                  hintText: 'Tresses collées avec rajouts',
                  validator: _required),
              const SizedBox(height: 20),
              const Text('Catégorie',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final c in {..._categories, _category})
                  _chip(ServiceCard.category(c), c == _category,
                      () => setState(() => _category = c)),
              ]),
              const SizedBox(height: 20),
              CustomTextField(
                  controller: _price,
                  label: 'Prix en CFA',
                  hintText: '8000',
                  keyboardType: TextInputType.number,
                  validator: (v) => (double.tryParse(v?.trim() ?? '') ?? 0) <= 0
                      ? 'Indiquez un prix en chiffres.'
                      : null),
              const SizedBox(height: 20),
              CustomTextField(
                  controller: _minutes,
                  label: 'Durée en minutes',
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '') ?? 0;
                    return n < 5 || n > 720
                        ? 'Entre 5 et 720 minutes.'
                        : null;
                  }),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final n in [30, 45, 60, 90, 120, 180])
                  _chip('$n', _minutes.text == '$n',
                      () => setState(() => _minutes.text = '$n')),
              ]),
              const SizedBox(height: 20),
              CustomTextField(
                  controller: _description,
                  label: 'Description',
                  hintText: 'Ce qui est compris, et comment se préparer.',
                  maxLines: 4,
                  validator: _required),
              if (_editing)
                SwitchListTile(
                    contentPadding: const EdgeInsets.only(top: 12),
                    title: const Text('Visible par les clients',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    value: _available,
                    activeTrackColor: AppColors.primary,
                    onChanged: (v) => setState(() => _available = v)),
            ]));
  }

  Widget _coverPicker() {
    final has = _newCover != null || _cover?.isNotEmpty == true;
    return Semantics(
        button: true,
        label: has ? 'Changer la photo' : 'Ajouter une photo de votre travail',
        excludeSemantics: true,
        child: Material(
            color: _photoMissing
                ? AppColors.orangePale
                : AppColors.navyBackground,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: _pickCover,
                child: SizedBox(
                    height: 220,
                    child: Stack(fit: StackFit.expand, children: [
                      if (_newCover != null)
                        Image.file(_newCover!, fit: BoxFit.cover)
                      else if (has)
                        Photo(_cover, label: '', radius: 0),
                      if (!has)
                        Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(LucideIcons.camera,
                                      size: 34, color: AppColors.primary),
                                  const SizedBox(height: 12),
                                  const Text('Une photo de votre travail',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryDark)),
                                  const SizedBox(height: 2),
                                  Text(
                                      _photoMissing
                                          ? 'Il en faut une pour publier.'
                                          : 'Prise à la lumière du jour, sans texte.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontSize: 15,
                                          color: AppColors.textMedium)),
                                ]))
                      else
                        Align(
                            alignment: Alignment.bottomRight,
                            child: Container(
                                margin: const EdgeInsets.all(12),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 9),
                                decoration: BoxDecoration(
                                    color: AppColors.primaryDark,
                                    borderRadius: BorderRadius.circular(20)),
                                child: const Text('Changer',
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white)))),
                    ])))));
  }

  Widget _gallery() => Wrap(spacing: 10, runSpacing: 10, children: [
        for (final p in _more)
          Stack(children: [
            Photo(p.imageUrl, label: '', width: 88, height: 88),
            Positioned(
                right: 0,
                top: 0,
                child: IconButton(
                    tooltip: 'Supprimer cette photo',
                    style: IconButton.styleFrom(
                        backgroundColor:
                            AppColors.primaryDark.withValues(alpha: .7)),
                    iconSize: 16,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _removePhoto(p),
                    icon: const Icon(LucideIcons.x, color: Colors.white))),
          ]),
        if (_more.length < _maxPhotos)
          Material(
              color: AppColors.navyBackground,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _adding ? null : _addPhoto,
                  child: SizedBox(
                      width: 88,
                      height: 88,
                      child: Center(
                          child: _adding
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2))
                              : const Icon(LucideIcons.imagePlus,
                                  semanticLabel: 'Ajouter une photo',
                                  color: AppColors.primary))))),
      ]);

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      side: BorderSide.none,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.navyBackground,
      labelStyle: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : AppColors.primary),
      onSelected: (_) => onTap());

  static String? _required(String? v) =>
      v == null || v.trim().isEmpty ? 'À remplir.' : null;
}
