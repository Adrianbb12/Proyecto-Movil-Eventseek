import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/event.dart';
import '../models/event_filters.dart';
import '../models/notification_item.dart';
import '../services/event_service.dart';
import '../services/favorites_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/event_category_helper.dart';
import '../widgets/animated_favorite_button.dart';
import '../widgets/common_widgets.dart';
import '../widgets/filters_dialog.dart';
import '../widgets/notifications_sheet.dart';
import 'create_event_screen.dart';
import 'event_detail_screen.dart';
import 'favorites_screen.dart';
import 'map_screen.dart';
import 'my_events_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  LatLng? _me;
  String? _locMessage;
  String? _eventsMessage;
  bool _loadingEvents = true;
  int _chip = 0;
  int _tab = 0;
  String _selectedCity = 'San Luis Potosí, SLP';

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  EventFilters _filters = const EventFilters();
  List<EventModel> _events = [];

  final _eventService = EventService();
  final _favoritesService = FavoritesService();
  final _notificationService = NotificationService();

  final _chips = AppCategories.exploreFilterChips;

  @override
  void initState() {
    super.initState();
    _favoritesService.init();
    _notificationService.init();
    _loadEvents();
    _locate();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Buenos días';
    if (hour >= 12 && hour < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  Future<void> _createEvent() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CreateEventScreen(me: _me)),
    );
    if (created == true) _loadEvents();
  }

  Future<void> _loadEvents() async {
    try {
      final events = await _eventService.fetchUpcomingEvents();
      if (!mounted) return;
      setState(() {
        _events = events;
        _eventsMessage = null;
        _loadingEvents = false;
      });

      _favoritesService.cacheEvents(events);
      _notificationService.checkUpcomingAttendanceEvents(events);
      _notificationService.checkUpcomingFavorites(events);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _eventsMessage = 'No se pudieron cargar los eventos: $error';
        _loadingEvents = false;
      });
    }
  }

  Future<void> _locate() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        setState(() => _locMessage = 'Activa el GPS para ver eventos cerca de ti');
        return;
      }

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        setState(() => _locMessage = 'Permiso de ubicación denegado');
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      final me = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() {
        _me = me;
        _locMessage = null;
      });
    } catch (_) {
      if (mounted) setState(() => _locMessage = 'No se pudo obtener tu ubicación');
    }
  }

  void _openDetail(EventModel event) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventDetailScreen(event: event),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _showCityPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: AppColors.border, width: 1.5)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Row(
                children: [
                  Icon(Icons.location_on, color: Color(0xFFF97316), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Ciudad de exploración',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Elige la ciudad donde deseas descubrir y explorar eventos.',
                style: TextStyle(color: AppColors.textDim, fontSize: 12),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: CityChips.cities.map((city) {
                  final sel = city == _selectedCity;
                  return ChoiceChip(
                    label: Text(city),
                    selected: sel,
                    onSelected: (_) {
                      setState(() => _selectedCity = city);
                      Navigator.pop(context);
                    },
                    selectedColor: AppColors.cyan.withOpacity(0.18),
                    backgroundColor: AppColors.field,
                    side: BorderSide(
                        color: sel ? AppColors.cyan : AppColors.border),
                    labelStyle: TextStyle(
                      color: sel ? AppColors.cyan : Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  String _normalize(String s) {
    return s
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .trim();
  }

  Future<void> _openFilters() async {
    final categories = _events.map((e) => e.category).toSet().toList()..sort();
    final result = await showFiltersDialog(
      context,
      current: _filters,
      categories: categories.isNotEmpty ? categories : AppCategories.list,
      hasLocation: _me != null,
    );
    if (result != null) setState(() => _filters = result);
  }

  List<EventModel> get _filtered {
    final query = _normalize(_searchController.text);

    return _events.where((e) {
      // 0. Filtros avanzados (precio, gratis, distancia, categorías)
      if (!_filters.matches(e, _me)) return false;

      // 1. Filtro de búsqueda (insensible a acentos y mayúsculas)
      if (query.isNotEmpty) {
        final matchesName = _normalize(e.name).contains(query);
        final matchesPlace = _normalize(e.place).contains(query);
        final matchesCat = _normalize(e.category).contains(query);
        final matchesDesc = _normalize(e.description).contains(query);
        if (!matchesName && !matchesPlace && !matchesCat && !matchesDesc) {
          return false;
        }
      }

      // 2. Filtro de categoría
      if (_chip != 0 && _chip < _chips.length) {
        final selectedCategory = _normalize(_chips[_chip]);
        final eventCategory = _normalize(e.category);
        if (!eventCategory.contains(selectedCategory) &&
            !selectedCategory.contains(eventCategory)) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_tab == 1) {
      body = MapScreen(
        events: _events,
        loading: _loadingEvents,
        eventsError: _eventsMessage,
        me: _me,
        locationMessage: _locMessage,
        onLocate: _locate,
        onCreateEvent: _createEvent,
      );
    } else if (_tab == 2) {
      body = FavoritesScreen(
        onExploreTap: () => setState(() => _tab = 0),
      );
    } else if (_tab == 3) {
      body = const MyEventsScreen(showBackButton: false);
    } else {
      body = _buildExploreView();
    }

    return Scaffold(
      body: body,
      floatingActionButton: _tab == 0
          ? FloatingActionButton(
              heroTag: 'create-event',
              tooltip: 'Crear evento',
              onPressed: _createEvent,
              backgroundColor: AppColors.purple,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      bottomNavigationBar: _bottomNav(),
    );
  }

  // ---------- Vista principal de Explorar (Enfocada en UX/UI) ----------
  Widget _buildExploreView() {
    final upcoming = _filtered;
    final carouselEvents = _events.take(6).toList();

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.cyan,
        backgroundColor: AppColors.card,
        onRefresh: _loadEvents,
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            // Barra superior con selector de ciudad y perfil
            _buildTopLocationBar(),
            const SizedBox(height: 18),

            // Saludo personalizado y encabezado UX
            _buildGreetingHeadline(),
            const SizedBox(height: 16),

            // Buscador limpio
            _buildSearchBar(),
            const SizedBox(height: 16),

            // Filtros de categoría en chips horizontales
            _buildCategoryChips(),
            const SizedBox(height: 22),

            // Sección 1: Carrusel de eventos ("Este fin de semana")
            if (!_loadingEvents && carouselEvents.isNotEmpty && _chip == 0) ...[
              _buildSectionHeader(
                title: 'Este fin de semana',
                actionLabel: 'Ver todos',
                onAction: () {
                  setState(() {
                    _chip = 0;
                    _searchController.clear();
                    _filters = const EventFilters();
                  });
                  if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      430,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                    );
                  }
                },
              ),
              const SizedBox(height: 12),
              _buildFeaturedCarousel(carouselEvents),
              const SizedBox(height: 24),
            ],

            // Mensajes de carga o error
            if (_loadingEvents)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(color: AppColors.purple),
                ),
              )
            else if (_eventsMessage != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.pink.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.pink.withOpacity(0.3)),
                ),
                child: Text(
                  _eventsMessage!,
                  style: const TextStyle(color: AppColors.pink, fontSize: 13),
                ),
              )
            else ...[
              // Sección 2: Lista vertical con acción "Ver todos" funcional
              _buildSectionHeader(
                title: _chip == 0
                    ? (_searchController.text.isNotEmpty ? 'Resultados de búsqueda' : 'Todos los eventos')
                    : _chips[_chip],
                actionLabel: (_chip != 0 || _searchController.text.isNotEmpty || _filters.isActive)
                    ? 'Ver todos (${_events.length})'
                    : '${upcoming.length} eventos',
                onAction: (_chip != 0 || _searchController.text.isNotEmpty || _filters.isActive)
                    ? () {
                        setState(() {
                          _chip = 0;
                          _searchController.clear();
                          _filters = const EventFilters();
                        });
                      }
                    : null,
              ),
              const SizedBox(height: 12),

              if (upcoming.isEmpty)
                _buildEmptyCategoryView()
              else
                ValueListenableBuilder<Set<String>>(
                  valueListenable: _favoritesService.favoriteIdsNotifier,
                  builder: (context, favIds, _) {
                    return Column(
                      children: upcoming.map((e) {
                        final isFav = favIds.contains(e.id);
                        return EventTile(
                          event: e,
                          isFavorite: isFav,
                          onFavoriteTap: () {
                            _favoritesService.toggleFavorite(e);
                          },
                          onTap: () => _openDetail(e),
                          distanceKm: _me == null
                              ? null
                              : const Distance()(_me!, e.position) / 1000,
                        );
                      }).toList(),
                    );
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------- 1. Top Location Bar ----------
  Widget _buildTopLocationBar() {
    return Row(
      children: [
        // Selector de ciudad con pin naranja/rojo y chevron
        InkWell(
          onTap: _showCityPicker,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF97316).withOpacity(0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.location_on,
                    size: 16,
                    color: Color(0xFFF97316),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _selectedCity.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down,
                  size: 18,
                  color: AppColors.textDim,
                ),
              ],
            ),
          ),
        ),
        const Spacer(),

        // Campana de notificaciones con badge interactivo
        ValueListenableBuilder<List<NotificationItem>>(
          valueListenable: _notificationService.notificationsNotifier,
          builder: (_, notifs, __) {
            final unread = _notificationService.unreadCount;
            final hasUnread = unread > 0;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  tooltip: 'Notificaciones',
                  onPressed: () => NotificationsSheet.show(context),
                  icon: Icon(
                    hasUnread
                        ? Icons.notifications_active
                        : Icons.notifications_none,
                    color: hasUnread ? AppColors.cyan : Colors.white,
                    size: 22,
                  ),
                ),
                if (hasUnread)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.pink,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.card, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.pink.withOpacity(0.5),
                            blurRadius: 6,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Center(
                        child: Text(
                          unread > 99 ? '99+' : '$unread',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),

        // Avatar de usuario
        GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ProfileScreen()),
          ),
          child: Container(
            margin: const EdgeInsets.only(left: 4),
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.purple, width: 1.5),
            ),
            child: const CircleAvatar(
              radius: 15,
              backgroundColor: AppColors.card,
              child: Icon(Icons.person, size: 18, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  // ---------- 2. Greeting & Headline ----------
  Widget _buildGreetingHeadline() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _greeting,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          '¿Qué está pasando hoy?',
          style: TextStyle(
            color: AppColors.textDim,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // ---------- 3. Search Bar ----------
  Widget _buildSearchBar() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Buscar eventos, artistas o lugares...',
              hintStyle:
                  const TextStyle(color: AppColors.textDim, fontSize: 13),
              prefixIcon: const Icon(Icons.search,
                  size: 20, color: AppColors.textDim),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear,
                          size: 18, color: AppColors.textDim),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    )
                  : null,
              filled: true,
              fillColor: AppColors.field,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide:
                    const BorderSide(color: AppColors.purple, width: 1.4),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _filters.isActive ? AppColors.cyan : AppColors.border,
            ),
          ),
          child: Badge(
            isLabelVisible: _filters.isActive,
            backgroundColor: AppColors.cyan,
            smallSize: 8,
            child: IconButton(
              tooltip: 'Filtros avanzados',
              icon: Icon(
                Icons.tune,
                color: _filters.isActive ? AppColors.cyan : Colors.white70,
                size: 20,
              ),
              onPressed: _openFilters,
            ),
          ),
        ),
      ],
    );
  }

  // ---------- 4. Category Chips ----------
  Widget _buildCategoryChips() {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final sel = i == _chip;
          return ChoiceChip(
            label: Text(_chips[i]),
            selected: sel,
            showCheckmark: false,
            onSelected: (_) => setState(() => _chip = i),
            labelStyle: TextStyle(
              color: sel ? Colors.white : AppColors.textDim,
              fontSize: 12,
              fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
            ),
            backgroundColor: AppColors.card,
            selectedColor: const Color(0xFFF97316),
            side: BorderSide(
              color: sel ? const Color(0xFFF97316) : AppColors.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          );
        },
      ),
    );
  }

  // ---------- 5. Section Header ----------
  Widget _buildSectionHeader({
    required String title,
    required String actionLabel,
    VoidCallback? onAction,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 18,
            letterSpacing: -0.3,
          ),
        ),
        InkWell(
          onTap: onAction,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              children: [
                Text(
                  actionLabel,
                  style: const TextStyle(
                    color: AppColors.cyan,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (onAction != null) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward,
                      size: 14, color: AppColors.cyan),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------- 6. Featured Horizontal Carousel ----------
  Widget _buildFeaturedCarousel(List<EventModel> events) {
    return SizedBox(
      height: 290,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: events.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final e = events[index];
          return _featuredCarouselCard(e);
        },
      ),
    );
  }

  Widget _featuredCarouselCard(EventModel e) {
    final catIcon = EventCategoryHelper.getIcon(e.category);
    final catGradient = EventCategoryHelper.getGradient(e.category);
    final isFav = _favoritesService.isFavorite(e.id);

    return Container(
      width: 275,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(e),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banner superior de la tarjeta con gradiente temático
            Container(
              height: 135,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: catGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Icon(catIcon, size: 54, color: Colors.white38),
                  ),
                  // Badge categoría
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        e.category.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  // Botón corazón favorito animado y reactivo
                  Positioned(
                    right: 10,
                    top: 10,
                    child: ValueListenableBuilder<Set<String>>(
                      valueListenable: _favoritesService.favoriteIdsNotifier,
                      builder: (context, favIds, _) {
                        final isFavorite = favIds.contains(e.id);
                        return AnimatedFavoriteButton(
                          isFavorite: isFavorite,
                          size: 18,
                          activeColor: AppColors.pink,
                          inactiveColor: Colors.white,
                          padding: const EdgeInsets.all(7),
                          backgroundDecoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.55),
                            shape: BoxShape.circle,
                          ),
                          onTap: () {
                            _favoritesService.toggleFavorite(e);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Contenido de la tarjeta
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.calendar_today,
                          size: 11, color: AppColors.pink),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          e.dateLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.place,
                          size: 11, color: AppColors.textDim),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          e.place,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textDim,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        e.price == 0 ? 'Gratis' : 'Desde ${e.priceLabel}',
                        style: TextStyle(
                          color: e.price == 0
                              ? AppColors.cyan
                              : const Color(0xFFF97316),
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.purple.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: AppColors.purple.withOpacity(0.3)),
                        ),
                        child: const Text(
                          'Detalles',
                          style: TextStyle(
                            color: AppColors.purple,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- 7. Estado vacío de categoría ----------
  Widget _buildEmptyCategoryView() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.field,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(Icons.search_off,
                  color: AppColors.textDim, size: 32),
            ),
            const SizedBox(height: 14),
            const Text(
              'No se encontraron eventos',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Prueba seleccionando otra categoría o cambiando la búsqueda.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textDim, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _chip = 0;
                  _filters = const EventFilters();
                });
              },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Restablecer filtros'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Barra de navegación inferior ----------
  Widget _bottomNav() {
    return BottomNavigationBar(
      currentIndex: _tab,
      onTap: (i) => setState(() => _tab = i),
      type: BottomNavigationBarType.fixed,
      backgroundColor: AppColors.card,
      selectedItemColor: const Color(0xFFF97316),
      unselectedItemColor: AppColors.textDim,
      selectedFontSize: 10,
      unselectedFontSize: 10,
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.explore), label: 'Explorar'),
        BottomNavigationBarItem(icon: Icon(Icons.map_outlined), label: 'Mapa'),
        BottomNavigationBarItem(
            icon: Icon(Icons.favorite_border), label: 'Favoritos'),
        BottomNavigationBarItem(
            icon: Icon(Icons.campaign_outlined), label: 'Mis Eventos'),
      ],
    );
  }
}
