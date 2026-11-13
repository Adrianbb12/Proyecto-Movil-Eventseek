import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/event.dart';
import '../services/event_service.dart';
import '../services/favorites_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_favorite_button.dart';
import '../widgets/common_widgets.dart';
import 'edit_event_screen.dart';

class EventDetailScreen extends StatefulWidget {
  final EventModel event;

  const EventDetailScreen({super.key, required this.event});

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  final _favoritesService = FavoritesService();
  late EventModel _event;
  bool _togglingFav = false;
  bool _togglingAtt = false;

  @override
  void initState() {
    super.initState();
    _event = widget.event;
    // Checamos si está por iniciar para asegurar notificaciones
    NotificationService().checkEventsStartingSoon([_event]);
  }

  Future<void> _toggleFavorite() async {
    if (_togglingFav) return;
    setState(() => _togglingFav = true);

    try {
      final isFav = await _favoritesService.toggleFavorite(_event);
      if (!mounted) return;
      setState(() {
        _event = _event.copyWith(isFavorite: isFav);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          content: Text(
            isFav
                ? '❤️ Agregado a tus favoritos. Te avisaremos de cualquier cambio o apertura.'
                : 'Eliminado de tus favoritos.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _togglingFav = false);
    }
  }

  Future<void> _openEdit() async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditEventScreen(event: _event)),
    );
    if (updated == true) {
      final refreshed = await EventService().fetchEventById(_event.id);
      if (mounted && refreshed != null) {
        setState(() => _event = refreshed);
      }
    }
  }

  Future<void> _toggleAttendance() async {
    if (_togglingAtt) return;
    setState(() => _togglingAtt = true);

    try {
      final isAtt = await _favoritesService.toggleAttendance(_event);
      if (!mounted) return;
      setState(() {
        _event = _event.copyWith(
          isAttending: isAtt,
          isFavorite: isAtt ? true : _event.isFavorite,
        );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor: isAtt ? AppColors.card : null,
          content: Row(
            children: [
              Icon(
                isAtt ? Icons.check_circle : Icons.info_outline,
                color: isAtt ? AppColors.cyan : Colors.white,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAtt
                      ? '🎉 ¡Asistencia confirmada! Evento guardado en tus favoritos.'
                      : 'Has cancelado tu confirmación de asistencia.',
                ),
              ),
            ],
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _togglingAtt = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _favoritesService.favoriteIdsNotifier,
        _favoritesService.attendingIdsNotifier,
      ]),
      builder: (context, _) {
        final isFav = _favoritesService.isFavorite(_event.id);
        final isAtt = _favoritesService.isAttending(_event.id);

        return Scaffold(
          backgroundColor: AppColors.bg,
          body: CustomScrollView(
            slivers: [
              _buildAppBar(isFav),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Badges de estado y categoría
                      _buildStatusBadges(),
                      const SizedBox(height: 12),

                      // Nombre del evento
                      Text(
                        _event.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Tarjeta de fecha y hora
                      _buildDateCard(),
                      const SizedBox(height: 12),

                      // Tarjeta de ubicación y mini mapa
                      _buildLocationCard(),
                      const SizedBox(height: 16),

                      // Notificación badge informativa
                      if (isFav) _buildNotificationInfoBanner(),
                      if (isFav) const SizedBox(height: 16),

                      // Sección de Descripción
                      const Text(
                        'Acerca de este evento',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          _event.description.isEmpty
                              ? 'No hay descripción disponible para este evento.'
                              : _event.description,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Información de precio y capacidad
                      _buildDetailsRow(),
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: _buildBottomBar(isFav, isAtt),
        );
      },
    );
  }

  Widget _buildAppBar(bool isFav) {
    return SliverAppBar(
      expandedHeight: 220,
      pinned: true,
      backgroundColor: AppColors.card,
      leading: Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.5),
          shape: BoxShape.circle,
        ),
        child: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      actions: [
        Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.5),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: const Icon(Icons.edit_outlined, color: Colors.white, size: 20),
            tooltip: 'Editar detalles del evento',
            onPressed: _openEdit,
          ),
        ),
        Container(
          margin: const EdgeInsets.all(8),
          child: AnimatedFavoriteButton(
            isFavorite: isFav,
            onTap: _toggleFavorite,
            size: 22,
            activeColor: AppColors.pink,
            inactiveColor: Colors.white,
            padding: const EdgeInsets.all(10),
            backgroundDecoration: BoxDecoration(
              color: Colors.black.withOpacity(0.5),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF3B1D8F),
                    Color(0xFF8B5CF6),
                    Color(0xFFEC4899),
                    Color(0xFF06B6D4),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.celebration,
                  size: 80,
                  color: Colors.white30,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    AppColors.bg.withOpacity(0.85),
                    AppColors.bg,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadges() {
    String statusText = 'PRÓXIMO';
    Color statusColor = AppColors.purple;

    if (_event.isOpenNow) {
      statusText = 'EN CURSO / ABIERTO';
      statusColor = AppColors.cyan;
    } else if (_event.isStartingSoon) {
      statusText = 'INICIA PRONTO';
      statusColor = Colors.amber;
    } else if (_event.isPast) {
      statusText = 'FINALIZADO';
      statusColor = AppColors.textDim;
    }

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _badge(_event.category.toUpperCase(), AppColors.purple),
        _badge(statusText, statusColor),
        if (_event.trending) _badge('TENDENCIA', AppColors.pink),
        _badge(_event.priceLabel, AppColors.cyan),
      ],
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildDateCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.pink.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.pink.withOpacity(0.3)),
            ),
            child: const Icon(Icons.calendar_month,
                color: AppColors.pink, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fecha y Hora',
                  style: TextStyle(
                    color: AppColors.textDim,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _event.dateLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_event.endDate != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Termina: ${_formatDate(_event.endDate!)}',
                    style: const TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} · ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildLocationCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.cyan.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cyan.withOpacity(0.3)),
                  ),
                  child: const Icon(Icons.location_on,
                      color: AppColors.cyan, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Lugar del Evento',
                        style: TextStyle(
                          color: AppColors.textDim,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _event.place,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Mini mapa interactivo
          SizedBox(
            height: 150,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: _event.position,
                initialZoom: 15,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.none,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.eventseek',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _event.position,
                      width: 40,
                      height: 40,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.card,
                          border: Border.all(color: AppColors.pink, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.pink.withOpacity(0.6),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.location_pin,
                          color: AppColors.pink,
                          size: 22,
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
    );
  }

  Widget _buildNotificationInfoBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.purple.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.purple.withOpacity(0.3)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.notifications_active, color: AppColors.cyan, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Notificaciones activadas: te avisaremos si el organizador edita la descripción, cuando el evento abra sus puertas o cerca de la hora de inicio.',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsRow() {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Costo de entrada',
                    style: TextStyle(color: AppColors.textDim, fontSize: 11)),
                const SizedBox(height: 4),
                Text(
                  _event.priceLabel,
                  style: const TextStyle(
                    color: AppColors.cyan,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Capacidad',
                    style: TextStyle(color: AppColors.textDim, fontSize: 11)),
                const SizedBox(height: 4),
                Text(
                  _event.capacity != null
                      ? '${_event.capacity} personas'
                      : 'Cupo abierto',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar(bool isFav, bool isAtt) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Row(
        children: [
          // Botón Favorito cuadrado animado
          AnimatedFavoriteButton(
            isFavorite: isFav,
            onTap: _toggleFavorite,
            size: 24,
            activeColor: AppColors.pink,
            inactiveColor: Colors.white,
            padding: const EdgeInsets.all(13),
            backgroundDecoration: BoxDecoration(
              color: isFav
                  ? AppColors.pink.withOpacity(0.18)
                  : AppColors.field,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isFav ? AppColors.pink : AppColors.border,
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Botón Confirmar Asistencia
          Expanded(
            child: isAtt
                ? OutlinedButton.icon(
                    onPressed: _toggleAttendance,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.cyan, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.check_circle,
                        color: AppColors.cyan, size: 20),
                    label: const Text(
                      'Asistencia Confirmada',
                      style: TextStyle(
                        color: AppColors.cyan,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  )
                : GradientButton(
                    label: 'Confirmar Asistencia',
                    loading: _togglingAtt,
                    onPressed: _toggleAttendance,
                  ),
          ),
        ],
      ),
    );
  }
}
