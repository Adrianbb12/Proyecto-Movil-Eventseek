import 'package:flutter/material.dart';

import '../models/event.dart';
import '../models/notification_item.dart';
import '../services/favorites_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/event_category_helper.dart';
import '../widgets/animated_favorite_button.dart';
import '../widgets/notifications_sheet.dart';
import 'event_detail_screen.dart';

class FavoritesScreen extends StatefulWidget {
  final VoidCallback? onExploreTap;

  const FavoritesScreen({super.key, this.onExploreTap});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final _favoritesService = FavoritesService();
  final _searchController = TextEditingController();

  List<EventModel> _favoriteEvents = [];
  bool _loading = true;
  String? _errorMessage;
  int _activeFilter = 0; // 0: Todos, 1: Asistiré, 2: Próximos, 3: Recurrentes

  final _filters = const [
    'Todos',
    'Asistiré',
    'Próximos',
    'Recurrentes',
  ];

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFavorites() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final events = await _favoritesService.fetchFavoriteEvents();
      if (!mounted) return;
      setState(() {
        _favoriteEvents = events;
        _loading = false;
      });

      // Checar eventos que están por iniciar
      NotificationService().checkUpcomingAttendanceEvents(events);
      NotificationService().checkUpcomingFavorites(events);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'No se pudieron cargar tus favoritos: $e';
        _loading = false;
      });
    }
  }

  List<EventModel> get _filteredEvents {
    final query = _searchController.text.trim().toLowerCase();

    return _favoriteEvents.where((e) {
      // 1. Filtro de texto
      if (query.isNotEmpty) {
        final matchesName = e.name.toLowerCase().contains(query);
        final matchesPlace = e.place.toLowerCase().contains(query);
        final matchesCat = e.category.toLowerCase().contains(query);
        if (!matchesName && !matchesPlace && !matchesCat) return false;
      }

      // 2. Filtro de categoría / pestaña
      switch (_activeFilter) {
        case 1: // Asistiré
          return _favoritesService.isAttending(e.id);
        case 2: // Próximos
          return !e.isPast;
        case 3: // Pasados / Recurrentes
          return e.isPast;
        default: // Todos
          return true;
      }
    }).toList();
  }

  Future<void> _toggleFavorite(EventModel event) async {
    final wasFav = _favoritesService.isFavorite(event.id);
    await _favoritesService.toggleFavorite(event);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Text(
          wasFav
              ? 'Eliminado de favoritos'
              : '❤️ Agregado a favoritos',
        ),
        action: SnackBarAction(
          label: 'DESHACER',
          textColor: AppColors.cyan,
          onPressed: () {
            _favoritesService.toggleFavorite(event);
            _loadFavorites();
          },
        ),
      ),
    );

    _loadFavorites();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _favoritesService.favoriteIdsNotifier,
        _favoritesService.attendingIdsNotifier,
      ]),
      builder: (context, _) {
        final list = _filteredEvents;

        return Scaffold(
          backgroundColor: AppColors.bg,
          body: SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                _buildSearchBar(),
                _buildFilterChips(),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.cyan,
                    backgroundColor: AppColors.card,
                    onRefresh: _loadFavorites,
                    child: _loading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.purple,
                            ),
                          )
                        : _errorMessage != null
                            ? _buildErrorView()
                            : list.isEmpty
                                ? _buildEmptyView()
                                : ListView.builder(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 12, 16, 24),
                                    itemCount: list.length,
                                    itemBuilder: (context, index) {
                                      final event = list[index];
                                      return _FavoriteCard(
                                        event: event,
                                        isAttending: _favoritesService
                                            .isAttending(event.id),
                                        onTap: () async {
                                          await Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  EventDetailScreen(event: event),
                                            ),
                                          );
                                          _loadFavorites();
                                        },
                                        onToggleFav: () =>
                                            _toggleFavorite(event),
                                      );
                                    },
                                  ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    final notifService = NotificationService();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.pink.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.pink.withOpacity(0.3)),
            ),
            child: const Icon(Icons.favorite, color: AppColors.pink, size: 20),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Mis Favoritos',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
              Text(
                '${_favoriteEvents.length} eventos guardados',
                style: const TextStyle(
                  color: AppColors.textDim,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const Spacer(),
          // Campana de notificaciones con badge de no leídas
          ValueListenableBuilder<List<NotificationItem>>(
            valueListenable: notifService.notificationsNotifier,
            builder: (_, notifs, __) {
              final unread = notifService.unreadCount;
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
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(color: Colors.white, fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Buscar en tus eventos favoritos...',
          hintStyle: const TextStyle(color: AppColors.textDim, fontSize: 12),
          prefixIcon:
              const Icon(Icons.search, size: 20, color: AppColors.textDim),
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
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.purple, width: 1.3),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final sel = i == _activeFilter;
          return ChoiceChip(
            label: Text(_filters[i]),
            selected: sel,
            showCheckmark: false,
            onSelected: (_) => setState(() => _activeFilter = i),
            labelStyle: TextStyle(
              color: sel ? AppColors.cyan : Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
            backgroundColor: AppColors.field,
            selectedColor: AppColors.cyan.withOpacity(0.15),
            side: BorderSide(
              color: sel ? AppColors.cyan : AppColors.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyView() {
    String message = 'Aún no tienes eventos guardados en favoritos.';
    String sub =
        'Explora eventos en tu ciudad y pulsa el corazón para guardarlos y recibir avisos de apertura o cambios.';

    if (_activeFilter == 1) {
      message = 'No has confirmado asistencia a eventos.';
      sub =
          'Cuando confirmes asistencia a un evento, aparecerá aquí como prioritario.';
    } else if (_activeFilter == 2) {
      message = 'No tienes eventos próximos en favoritos.';
      sub = 'Los eventos futuros que guardes aparecerán listados aquí.';
    } else if (_activeFilter == 3) {
      message = 'No hay eventos recurrentes.';
      sub =
          'Los eventos a los que asististe o que volverán a ocurrir se agrupan en esta sección.';
    }

    return ListView(
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.12),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: AppColors.field,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Icon(
                    Icons.favorite_border,
                    size: 42,
                    color: AppColors.textDim,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  sub,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textDim,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                if (widget.onExploreTap != null)
                  SizedBox(
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: widget.onExploreTap,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.purple,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                      ),
                      icon: const Icon(Icons.explore,
                          size: 18, color: Colors.white),
                      label: const Text(
                        'Explorar Eventos',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.pink, fontSize: 13),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadFavorites,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  final EventModel event;
  final bool isAttending;
  final VoidCallback onTap;
  final VoidCallback onToggleFav;

  const _FavoriteCard({
    required this.event,
    required this.isAttending,
    required this.onTap,
    required this.onToggleFav,
  });

  @override
  Widget build(BuildContext context) {
    final e = event;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAttending ? AppColors.cyan.withOpacity(0.6) : AppColors.border,
          width: isAttending ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera de la tarjeta con gradiente
            Container(
              height: 90,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: EventCategoryHelper.getGradient(e.category),
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Icon(
                      EventCategoryHelper.getIcon(e.category),
                      size: 40,
                      color: Colors.white24,
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: _chipBadge(
                      e.category.toUpperCase(),
                      EventCategoryHelper.getColor(e.category),
                    ),
                  ),
                  if (e.isOpenNow)
                    Positioned(
                      left: 10,
                      bottom: 8,
                      child: _chipBadge('EN CURSO / ABIERTO', AppColors.cyan),
                    )
                  else if (e.isStartingSoon)
                    Positioned(
                      left: 10,
                      bottom: 8,
                      child: _chipBadge('INICIA PRONTO', Colors.amber),
                    )
                  else if (e.isPast)
                    Positioned(
                      left: 10,
                      bottom: 8,
                      child: _chipBadge('RECURRENTE', AppColors.textDim),
                    ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: AnimatedFavoriteButton(
                      isFavorite: true,
                      onTap: onToggleFav,
                      size: 20,
                      padding: const EdgeInsets.all(7),
                    ),
                  ),
                ],
              ),
            ),

            // Contenido de la tarjeta
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          e.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        e.priceLabel,
                        style: const TextStyle(
                          color: AppColors.cyan,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.calendar_today,
                          size: 12, color: AppColors.pink),
                      const SizedBox(width: 5),
                      Text(
                        e.dateLabel,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.place,
                          size: 12, color: AppColors.textDim),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          e.place,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textDim,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (isAttending)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.cyan.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: AppColors.cyan.withOpacity(0.4)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle,
                                  color: AppColors.cyan, size: 14),
                              SizedBox(width: 4),
                              Text(
                                'Asistiré',
                                style: TextStyle(
                                  color: AppColors.cyan,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const Spacer(),
                      Row(
                        children: const [
                          Icon(Icons.notifications_active,
                              size: 14, color: AppColors.cyan),
                          SizedBox(width: 4),
                          Text(
                            'Avisos activos',
                            style: TextStyle(
                              color: AppColors.cyan,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 6),
                          Icon(Icons.chevron_right,
                              size: 16, color: AppColors.textDim),
                        ],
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

  Widget _chipBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.9),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
