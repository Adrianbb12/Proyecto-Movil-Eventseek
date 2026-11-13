import 'package:flutter/material.dart';

import '../models/event.dart';
import '../services/event_service.dart';
import '../theme/app_theme.dart';
import '../utils/event_category_helper.dart';
import 'create_event_screen.dart';
import 'edit_event_screen.dart';
import 'event_detail_screen.dart';

class MyEventsScreen extends StatefulWidget {
  const MyEventsScreen({super.key});

  @override
  State<MyEventsScreen> createState() => _MyEventsScreenState();
}

class _MyEventsScreenState extends State<MyEventsScreen> {
  final _eventService = EventService();

  List<EventModel> _myEvents = [];
  bool _loading = true;
  String? _errorMessage;
  int _statusFilter = 0; // 0: Todos, 1: En curso/Abiertos, 2: Publicados, 3: Finalizados

  final _filterOptions = const [
    'Todos',
    'En curso',
    'Publicados',
    'Finalizados',
  ];

  @override
  void initState() {
    super.initState();
    _loadMyEvents();
  }

  Future<void> _loadMyEvents() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final events = await _eventService.fetchMyEvents();
      if (!mounted) return;
      setState(() {
        _myEvents = events;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'No se pudieron cargar tus eventos: $e';
        _loading = false;
      });
    }
  }

  List<EventModel> get _filteredEvents {
    switch (_statusFilter) {
      case 1:
        return _myEvents
            .where((e) =>
                e.status.toLowerCase() == 'en curso' ||
                e.status.toLowerCase() == 'abierto')
            .toList();
      case 2:
        return _myEvents
            .where((e) => e.status.toLowerCase() == 'publicado')
            .toList();
      case 3:
        return _myEvents
            .where((e) =>
                e.status.toLowerCase() == 'finalizado' || e.isPast)
            .toList();
      default:
        return _myEvents;
    }
  }

  Future<void> _openEdit(EventModel event) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditEventScreen(event: event)),
    );
    if (updated == true) {
      _loadMyEvents();
    }
  }

  Future<void> _openCreate() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CreateEventScreen()),
    );
    if (created == true) {
      _loadMyEvents();
    }
  }

  @override
  Widget build(BuildContext context) {
    final events = _filteredEvents;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildFilterChips(),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.cyan,
                backgroundColor: AppColors.card,
                onRefresh: _loadMyEvents,
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.purple,
                        ),
                      )
                    : _errorMessage != null
                        ? _buildErrorView()
                        : events.isEmpty
                            ? _buildEmptyView()
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                    16, 12, 16, 24),
                                itemCount: events.length,
                                itemBuilder: (context, index) {
                                  final event = events[index];
                                  return _MyEventCard(
                                    event: event,
                                    onEdit: () => _openEdit(event),
                                    onView: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => EventDetailScreen(
                                              event: event),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'my-events-create',
        onPressed: _openCreate,
        backgroundColor: AppColors.purple,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Nuevo Evento',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.cyan.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.cyan.withOpacity(0.3)),
            ),
            child: const Icon(Icons.campaign, color: AppColors.cyan, size: 20),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Mis Eventos',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
              Text(
                '${_myEvents.length} eventos creados por ti',
                style: const TextStyle(
                  color: AppColors.textDim,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        scrollDirection: Axis.horizontal,
        itemCount: _filterOptions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final sel = i == _statusFilter;
          return ChoiceChip(
            label: Text(_filterOptions[i]),
            selected: sel,
            showCheckmark: false,
            onSelected: (_) => setState(() => _statusFilter = i),
            labelStyle: TextStyle(
              color: sel ? Colors.white : AppColors.textDim,
              fontSize: 11,
              fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
            ),
            backgroundColor: AppColors.field,
            selectedColor: AppColors.purple,
            side: BorderSide(
              color: sel ? AppColors.purple : AppColors.border,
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
    return ListView(
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.14),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.field,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Icon(
                    Icons.event_available,
                    size: 40,
                    color: AppColors.textDim,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Aún no has creado eventos',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Publica tus propias fiestas, torneos, conferencias o talleres y compártelos con la comunidad.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textDim,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _openCreate,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.purple,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.add, color: Colors.white, size: 18),
                  label: const Text(
                    'Crear mi primer evento',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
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
              onPressed: _loadMyEvents,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyEventCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback onEdit;
  final VoidCallback onView;

  const _MyEventCard({
    required this.event,
    required this.onEdit,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    final catIcon = EventCategoryHelper.getIcon(event.category);
    final catGradient = EventCategoryHelper.getGradient(event.category);

    String statusLabel = 'PUBLICADO';
    Color statusColor = AppColors.purple;

    if (event.status.toLowerCase() == 'en curso' ||
        event.status.toLowerCase() == 'abierto') {
      statusLabel = 'EN CURSO / ABIERTO';
      statusColor = AppColors.cyan;
    } else if (event.status.toLowerCase() == 'finalizado' || event.isPast) {
      statusLabel = 'FINALIZADO';
      statusColor = AppColors.textDim;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner superior con degradado e iconos
          Container(
            height: 90,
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
                  child: Icon(catIcon, size: 48, color: Colors.white24),
                ),
                Positioned(
                  left: 12,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      event.category.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      statusLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Información del evento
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
                        event.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      event.priceLabel,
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
                      event.dateLabel,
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
                        event.place,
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
                if (event.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    event.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textDim,
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                // Botones de acción: Editar detalles y Ver detalle
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onEdit,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.purple),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        icon: const Icon(Icons.edit_outlined,
                            size: 16, color: AppColors.purple),
                        label: const Text(
                          'Editar Detalles',
                          style: TextStyle(
                            color: AppColors.purple,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: onView,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.field,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        icon: const Icon(Icons.visibility_outlined,
                            size: 16, color: Colors.white70),
                        label: const Text(
                          'Ver Evento',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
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
}
