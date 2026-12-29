import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/models/service.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/segments.dart';
import '../../../core/widgets/ui.dart';
import '../widgets/service_card.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});
  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';
  String? _fromLink;
  String? _searchFromLink;
  bool _priceAscending = false;
  bool _topRated = false;
  bool _nearbyFirst = false;

  /// Quelques puces correspondent à une spécialité de prestataire
  /// (ex. Tatouage, Barbier) plutôt qu'à une catégorie de service.
  static const _specialtyLabels = {
    'Tattoo': 'Tatouage',
    'Barber': 'Barbier',
    'Wellness': 'Bien-être',
    'Fitness': 'Fitness',
    'Massage': 'Massage',
    'Hair': 'Coiffure',
    'Nails': 'Ongles',
    'Makeup': 'Maquillage',
    'Skincare': 'Esthétique',
    'Eyebrows': 'Sourcils',
    'Eyelashes': 'Cils',
    'Other': 'Autre',
  };
  static const _categories = [
    'All',
    'Hair',
    'Nails',
    'Barber',
    'Makeup',
    'Skincare',
    'Massage',
    'Eyebrows',
    'Eyelashes',
    'Tattoo',
    'Wellness',
    'Fitness',
    'Other'
  ];
  String _label(String value) =>
      value == 'All' ? 'Toutes' : ServiceCard.category(value);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadServices());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final params = GoRouterState.of(context).uri.queryParameters;
    final search = params['search'];
    final category = params['category'];
    if (search != null && search != _searchFromLink) {
      _searchController.text = search;
      _searchFromLink = _searchQuery = search;
    }
    if (category != null &&
        category != _fromLink &&
        _categories.contains(category)) {
      _fromLink = _selectedCategory = category;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadServices() => context.read<ServiceProvider>().fetchServices();

  List<Service> _filteredServices(List<Service> services) {
    final query = _searchQuery.trim().toLowerCase();
    final myCity = _cityOf(context.read<AuthProvider>().user?.location);
    final result = services.where((service) {
      final technician = service.technician;
      final specialty = technician?.specialty?.toLowerCase() ?? '';
      final chipLabel = _specialtyLabels[_selectedCategory]?.toLowerCase();
      final matchesCategory = _selectedCategory == 'All' ||
          service.category.toLowerCase() == _selectedCategory.toLowerCase() ||
          (chipLabel != null && specialty == chipLabel) ||
          specialty == _selectedCategory.toLowerCase();
      final matchesSearch = query.isEmpty ||
          service.name.toLowerCase().contains(query) ||
          service.description.toLowerCase().contains(query) ||
          service.category.toLowerCase().contains(query) ||
          _label(service.category).toLowerCase().contains(query) ||
          (technician?.fullName.toLowerCase().contains(query) ?? false) ||
          (technician?.location?.toLowerCase().contains(query) ?? false) ||
          (technician?.specialty?.toLowerCase().contains(query) ?? false);
      return matchesCategory && matchesSearch;
    }).toList();
    if (_topRated) {
      result.sort((a, b) => (b.technician?.ratingAvg ?? 0)
          .compareTo(a.technician?.ratingAvg ?? 0));
    } else if (_priceAscending) {
      result.sort((a, b) => a.price.compareTo(b.price));
    }
    if (_nearbyFirst && myCity != null) {
      // deux groupes, pour garder l'ordre choisi dans chacun
      bool near(Service s) => _cityOf(s.technician?.location) == myCity;
      return [
        ...result.where(near),
        ...result.where((s) => !near(s)),
      ];
    }
    return result;
  }

  static String? _cityOf(String? location) {
    if (location == null || location.isEmpty) return null;
    // Formats attendus : « Douala, Bonapriso » ou « Bonapriso, Douala »
    for (final part in location.split(',')) {
      final city = part.trim();
      if (city.toLowerCase().startsWith('douala')) return 'douala';
      if (city.toLowerCase().startsWith('yaound')) return 'yaounde';
    }
    return location.split(',').first.trim().toLowerCase();
  }

  /// Tris et disponibilité ; la catégorie se choisit directement dans la page.
  void _filters() {
    var next = (_priceAscending, _topRated, _nearbyFirst);
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheet) => StatefulBuilder(
            builder: (context, set) => SafeArea(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Affiner',
                              style: TextStyle(
                                  fontSize: 26,
                                  letterSpacing: -0.9,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryDark)),
                          _switch('Moins cher d’abord', next.$1,
                              (v) => set(() => next = (v, false, next.$3))),
                          _switch('Mieux notés d’abord', next.$2,
                              (v) => set(() => next = (false, v, next.$3))),
                          _switch('Dans ma ville d’abord', next.$3,
                              (v) => set(() => next = (next.$1, next.$2, v))),
                          const SizedBox(height: 14),
                          CustomButton(
                              text: 'Voir les résultats',
                              onPressed: () {
                                setState(() {
                                  _priceAscending = next.$1;
                                  _topRated = next.$2;
                                  _nearbyFirst = next.$3;
                                });
                                Navigator.pop(sheet);
                              }),
                        ])))));
  }

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label,
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          value: value,
          activeTrackColor: AppColors.primary,
          onChanged: onChanged);

  void _reset() => setState(() {
        _searchController.clear();
        _searchQuery = '';
        _selectedCategory = 'All';
        _priceAscending = false;
        _topRated = false;
        _nearbyFirst = false;
      });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ServiceProvider>();
    final found = _filteredServices(provider.services);
    return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
                onRefresh: provider.fetchServices,
                child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverToBoxAdapter(
                          child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                              child: SearchField(
                                  controller: _searchController,
                                  hintText: 'Tresses, barbe, Bonapriso…',
                                  onChanged: (v) =>
                                      setState(() => _searchQuery = v),
                                  onFilterTap: _filters))),
                      SliverToBoxAdapter(
                          child: Segments(
                              items: [
                            for (final c in _categories) (_label(c), 0)
                          ],
                              selected: _categories.indexOf(_selectedCategory),
                              onSelected: (i) => setState(
                                  () => _selectedCategory = _categories[i]))),
                      SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                          sliver: provider.isLoading && provider.services.isEmpty
                              ? const SliverToBoxAdapter(
                                  child: Skeleton(height: 112, count: 4))
                              : provider.error != null &&
                                      provider.services.isEmpty
                                  ? SliverToBoxAdapter(
                                      child: EmptyView.failed(_loadServices))
                                  : found.isEmpty
                                      ? SliverToBoxAdapter(
                                          child: EmptyView(
                                              title: 'Aucun résultat',
                                              message:
                                                  'Essayez un autre mot ou une autre catégorie.',
                                              action: 'Tout afficher',
                                              onAction: _reset))
                                      : SliverList.builder(
                                          itemCount: found.length,
                                          itemBuilder: (_, i) =>
                                              ServiceCard(service: found[i]))),
                    ]))));
  }
}
