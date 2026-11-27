import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/event.dart';
import '../models/event_filters.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/filters_dialog.dart';
import '../utils/event_category_helper.dart';
import 'event_detail_screen.dart';

/// Mapa a pantalla completa estilo Google Maps: buscador y categorías arriba,
/// hoja deslizable "Eventos disponibles" abajo.
/// Los eventos y la ubicación los carga HomeScreen y llegan por parámetro.
class MapScreen extends StatefulWidget {
  final List<EventModel> events;
  final bool loading;
  final String? eventsError;
  final LatLng? me;
  final String? locationMessage;
  final VoidCallback onLocate;
  final VoidCallback onCreateEvent;

  const MapScreen({
    super.key,
    required this.events,
    required this.loading,
    required this.eventsError,
    required this.me,
    required this.locationMessage,
    required this.onLocate,
    required this.onCreateEvent,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const _fallback = LatLng(19.4326, -99.1332); // CDMX
  static const _sheetMin = 0.13;
  static const _sheetMid = 0.45;

  final _map = MapController();
  final _sheet = DraggableScrollableController();
  final _search = TextEditingController();

  bool _mapReady = false;
  LatLngBounds? _bounds;
  EventFilters _filters = const EventFilters();
  EventModel? _selected;

  @override
  void didUpdateWidget(MapScreen old) {
    super.didUpdateWidget(old);
    if (old.me == null && widget.me != null && _mapReady) {
      _map.move(widget.me!, 14.5);
    }
  }

  @override
  void dispose() {
    _sheet.dispose();
    _search.dispose();
    super.dispose();
  }

  static String _normalize(String s) {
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

  String get _query => _normalize(_search.text);

  List<String> get _categories =>
      (widget.events.map((e) => e.category).toSet().toList()..sort());

  /// Eventos que cumplen búsqueda y filtros (son los que se pintan en el mapa).
  List<EventModel> get _matching {
    final q = _query;
    return widget.events
        .where((e) =>
            _filters.matches(e, widget.me) &&
            (q.isEmpty ||
                _normalize(e.name).contains(q) ||
                _normalize(e.place).contains(q) ||
                _normalize(e.description).contains(q) ||
                _normalize(e.category).contains(q)))
        .toList();
  }

  /// Lista de la hoja: con búsqueda o filtros, todos los que cumplen;
  /// sin ellos, solo los visibles en el mapa. El seleccionado va primero.
  List<EventModel> _sheetEvents(List<EventModel> matching) {
    final narrowToMap = _query.isEmpty && !_filters.isActive && _bounds != null;
    final list = narrowToMap
        ? matching.where((e) => _bounds!.contains(e.position)).toList()
        : [...matching];

    final me = widget.me;
    if (me != null) {
      list.sort((a, b) => const Distance()(me, a.position)
          .compareTo(const Distance()(me, b.position)));
    }
    if (_selected != null) {
      list
        ..remove(_selected)
        ..insert(0, _selected!);
    }
    return list;
  }

  void _select(EventModel e) {
    if (_selected == e) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => EventDetailScreen(event: e)),
      );
      return;
    }
    setState(() => _selected = e);
    _map.move(e.position, max(_map.camera.zoom, 15));
    if (_sheet.size < _sheetMid) _animateSheet(_sheetMid);
  }

  void _animateSheet(double size) {
    _sheet.animateTo(size,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  void _recenter() {
    if (widget.me != null && _mapReady) {
      _map.move(widget.me!, 14.5);
    } else {
      widget.onLocate();
    }
  }

  Future<void> _openFilters() async {
    final result = await showFiltersDialog(
      context,
      current: _filters,
      categories: _categories,
      hasLocation: widget.me != null,
    );
    if (result != null) setState(() => _filters = result);
  }

  void _toggleType(String c) {
    final types = {..._filters.types};
    types.contains(c) ? types.remove(c) : types.add(c);
    setState(() => _filters = _filters.withTypes(types));
  }

  @override
  Widget build(BuildContext context) {
    final matching = _matching;
    final sheetEvents = _sheetEvents(matching);

    return Stack(
      children: [
        _mapView(matching),
        Positioned(top: 0, left: 0, right: 0, child: _topBar()),
        _eventsSheet(sheetEvents),
      ],
    );
  }

  // ---------- Mapa ----------
  Widget _mapView(List<EventModel> events) {
    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: widget.me ?? _fallback,
        initialZoom: 14.5,
        onMapReady: () {
          _mapReady = true;
          setState(() => _bounds = _map.camera.visibleBounds);
        },
        onPositionChanged: (camera, _) =>
            setState(() => _bounds = camera.visibleBounds),
        onTap: (_, _) => setState(() => _selected = null),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.eventseek',
          tileBuilder: darkModeTileBuilder,
        ),
        MarkerLayer(
          markers: [
            ...events.map((e) {
              final sel = e == _selected;
              final catColor = EventCategoryHelper.getColor(e.category);
              final catIcon = EventCategoryHelper.getIcon(e.category);
              final color = sel ? AppColors.cyan : catColor;




              final size = sel ? 52.0 : 40.0;
              return Marker(
                point: e.position,
                width: size,
                height: size,
                child: GestureDetector(
                  onTap: () => _select(e),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.card,
                      border: Border.all(color: color, width: sel ? 3 : 2),
                      boxShadow: [
                        BoxShadow(
                            color: color.withValues(alpha: 0.6),
                            blurRadius: 12),
                      ],
                    ),
                    child: Icon(catIcon,
                        size: sel ? 24 : 18, color: color),
                  ),
                ),
              );
            }),
            if (widget.me != null)
              Marker(
                point: widget.me!,
                width: 28,
                height: 28,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.cyan,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.cyan.withValues(alpha: 0.7),
                          blurRadius: 14),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SimpleAttributionWidget(
          source: Text('© OpenStreetMap', style: TextStyle(fontSize: 9)),
        ),
      ],
    );
  }

  // ---------- Buscador, filtros y categorías (flotando sobre el mapa) ----------
  Widget _topBar() {
    final shadow = [
      BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 10),
    ];

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: shadow),
                    child: TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Buscar eventos, lugares...',
                        hintStyle: const TextStyle(
                            color: AppColors.textDim, fontSize: 13),
                        prefixIcon: const Icon(Icons.search,
                            size: 20, color: AppColors.textDim),
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Borrar búsqueda',
                                icon: const Icon(Icons.close,
                                    size: 18, color: AppColors.textDim),
                                onPressed: () =>
                                    setState(() => _search.clear()),
                              ),
                        filled: true,
                        fillColor: AppColors.card,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: Colors.transparent,
                  child: Ink(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [AppColors.purple, AppColors.pink]),
                      shape: BoxShape.circle,
                      boxShadow: shadow,
                    ),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _openFilters,
                      child: Center(
                        child: Badge(
                          isLabelVisible: _filters.isActive,
                          backgroundColor: AppColors.cyan,
                          smallSize: 10,
                          child: const Icon(Icons.tune, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final c = _categories[i];
                final sel = _filters.types.contains(c);
                return FilterChip(
                  label: Text(c),
                  selected: sel,
                  showCheckmark: false,
                  onSelected: (_) => _toggleType(c),
                  labelStyle: TextStyle(
                      color: sel ? AppColors.cyan : Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                  backgroundColor: AppColors.card,
                  selectedColor: AppColors.field,
                  elevation: 3,
                  side: BorderSide(
                      color: sel ? AppColors.cyan : AppColors.border),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                );
              },
            ),
          ),
          if (widget.locationMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: _pill(Icons.location_off, widget.locationMessage!),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 10, 12, 0),
            child: FloatingActionButton.small(
              heroTag: 'recenter',
              tooltip: 'Mi ubicación',
              onPressed: _recenter,
              backgroundColor: AppColors.card,
              child: const Icon(Icons.my_location, color: AppColors.cyan),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 12, 0),
            child: FloatingActionButton.small(
              heroTag: 'create-event-map',
              tooltip: 'Crear evento',
              onPressed: widget.onCreateEvent,
              backgroundColor: AppColors.purple,
              child: const Icon(Icons.add, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.pink),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppColors.pink),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: const TextStyle(color: AppColors.pink, fontSize: 11)),
          ),
          GestureDetector(
            onTap: widget.onLocate,
            child: const Text('Reintentar',
                style: TextStyle(
                    color: AppColors.cyan,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  // ---------- Hoja deslizable "Eventos disponibles" ----------
  Widget _eventsSheet(List<EventModel> events) {
    final me = widget.me;
    final narrowed = _query.isNotEmpty || _filters.isActive;

    return DraggableScrollableSheet(
      controller: _sheet,
      initialChildSize: _sheetMin,
      minChildSize: _sheetMin,
      maxChildSize: 0.92,
      snap: true,
      snapSizes: const [_sheetMid],
      builder: (context, scroll) => Container(
        decoration: BoxDecoration(
          color: AppColors.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: const Border(top: BorderSide(color: AppColors.border)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.5), blurRadius: 16),
          ],
        ),
        child: CustomScrollView(
          controller: scroll,
          slivers: [
            SliverToBoxAdapter(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _animateSheet(
                    _sheet.size < _sheetMid - 0.05 ? _sheetMid : _sheetMin),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Eventos disponibles',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800)),
                          ),
                          if (!widget.loading)
                            Text('${events.length}',
                                style: const TextStyle(
                                    color: AppColors.cyan,
                                    fontWeight: FontWeight.w800)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                            narrowed
                                ? 'Según tu búsqueda y filtros'
                                : 'En esta zona del mapa',
                            style: const TextStyle(
                                color: AppColors.textDim, fontSize: 11)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.loading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (widget.eventsError != null || events.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    widget.eventsError ??
                        (narrowed
                            ? 'Ningún evento cumple tu búsqueda.'
                            : 'No hay eventos en esta zona. Mueve el mapa.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: widget.eventsError != null
                            ? AppColors.pink
                            : AppColors.textDim,
                        fontSize: 12),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverList.builder(
                  itemCount: events.length,
                  itemBuilder: (_, i) {
                    final e = events[i];
                    return EventTile(
                      event: e,
                      selected: e == _selected,
                      distanceKm: me == null
                          ? null
                          : const Distance()(me, e.position) / 1000,
                      onTap: () => _select(e),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
