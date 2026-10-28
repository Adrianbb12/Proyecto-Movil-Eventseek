import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/event.dart';
import '../services/event_service.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final MapController _map = MapController();
  bool _mapReady = false;

  // Centro por defecto mientras se obtiene el GPS (CDMX)
  static const _fallback = LatLng(19.4326, -99.1332);

  LatLng? _me;
  String? _locMessage;
  String? _eventsMessage;
  bool _loadingEvents = true;
  bool _splitMode = true;
  int _chip = 0;
  int _tab = 0;
  List<EventModel> _events = [];
  final _eventService = EventService();

  final _chips = const [
    'Destacados',
    'Deportes',
    'Fiestas',
    'Convenciones',
    'Juegos de mesa',
  ];

  @override
  void initState() {
    super.initState();
    _loadEvents();
    _locate();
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
      if (_mapReady) _map.move(me, 14.5);
    } catch (_) {
      if (mounted) setState(() => _locMessage = 'No se pudo obtener tu ubicación');
    }
  }

  void _recenter() {
    if (_me != null && _mapReady) {
      _map.move(_me!, 14.5);
    } else {
      _locate();
    }
  }

  List<EventModel> get _filtered {
    if (_chip == 0) return _events.where((e) => e.trending).toList();
    final cat = _chips[_chip];
    return _events.where((e) => e.category == cat).toList();
  }

  @override
  Widget build(BuildContext context) {
    final featuredEvents = _events.where((e) => e.trending).toList();
    final featured = featuredEvents.isNotEmpty
        ? featuredEvents.first
        : (_events.isEmpty ? null : _events.first);
    final upcoming = _filtered;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            _searchBar(),
            _chipsRow(),
            _modeToggle(),
            if (_splitMode) _mapView(),
            if (_locMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    const Icon(Icons.location_off,
                        size: 14, color: AppColors.pink),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(_locMessage!,
                          style: const TextStyle(
                              color: AppColors.pink, fontSize: 11)),
                    ),
                    TextButton(
                        onPressed: _locate,
                        child: const Text('Reintentar',
                            style: TextStyle(fontSize: 11))),
                  ],
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  _sectionTitle(Icons.explore, 'Explora en el Mapa',
                      trailing: '${_events.length} eventos disponibles'),
                  const SizedBox(height: 10),
                  if (_loadingEvents)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_eventsMessage != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        _eventsMessage!,
                        style: const TextStyle(color: AppColors.pink),
                      ),
                    )
                  else if (featured != null)
                    _featuredCard(featured),
                  if (featured != null) const SizedBox(height: 20),
                  _sectionTitle(Icons.near_me, 'Próximos eventos cerca de ti',
                      trailing: 'Ver todos ›'),
                  const SizedBox(height: 10),
                  ...upcoming.map(_eventTile),
                  if (!_loadingEvents && _eventsMessage == null && upcoming.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text('No hay eventos en esta categoría',
                            style: TextStyle(color: AppColors.textDim)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _bottomNav(),
    );
  }

  // ---------- Header ----------
  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
                gradient: AppColors.gradient, shape: BoxShape.circle),
            child: const Icon(Icons.graphic_eq, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('VibePulse',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15)),
              Row(
                children: [
                  Icon(Icons.location_on, size: 11, color: AppColors.cyan),
                  SizedBox(width: 2),
                  Text('Cerca de ti',
                      style: TextStyle(color: AppColors.cyan, fontSize: 11)),
                ],
              ),
            ],
          ),
          const Spacer(),
          Stack(
            children: [
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.notifications_none, color: Colors.white),
              ),
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                      color: AppColors.pink, shape: BoxShape.circle),
                ),
              ),
            ],
          ),
          const CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.purple,
            child: Icon(Icons.person, size: 18, color: Colors.white),
          ),
        ],
      ),
    );
  }

  // ---------- Buscador ----------
  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Buscar lugares, fiestas, festivales...',
                hintStyle:
                    const TextStyle(color: AppColors.textDim, fontSize: 12),
                prefixIcon: const Icon(Icons.search,
                    size: 20, color: AppColors.textDim),
                suffixIcon: const Icon(Icons.mic_none,
                    size: 20, color: AppColors.textDim),
                filled: true,
                fillColor: AppColors.field,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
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
                  borderSide:
                      const BorderSide(color: AppColors.purple, width: 1.3),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [AppColors.purple, AppColors.pink]),
                borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.tune, color: Colors.white),
          ),
        ],
      ),
    );
  }

  // ---------- Chips de categorías ----------
  Widget _chipsRow() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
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
                color: sel ? AppColors.cyan : Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600),
            backgroundColor: AppColors.field,
            selectedColor: AppColors.cyan.withOpacity(0.15),
            side: BorderSide(color: sel ? AppColors.cyan : AppColors.border),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
          );
        },
      ),
    );
  }

  // ---------- Toggle Modo Dividido / Solo Lista ----------
  Widget _modeToggle() {
    Widget item(String label, IconData icon, bool value) {
      final sel = _splitMode == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _splitMode = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              gradient: sel
                  ? const LinearGradient(
                      colors: [AppColors.purple, Color(0xFF7C5CE6)])
                  : null,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon,
                    size: 16, color: sel ? Colors.white : AppColors.textDim),
                const SizedBox(width: 6),
                Text(label,
                    style: TextStyle(
                        color: sel ? Colors.white : AppColors.textDim,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            item('Modo Dividido', Icons.dashboard_outlined, true),
            item('Solo Lista', Icons.view_list_outlined, false),
          ],
        ),
      ),
    );
  }

  // ---------- Mapa ----------
  Widget _mapView() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 230,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: _me ?? _fallback,
                  initialZoom: 14.5,
                  onMapReady: () {
                    _mapReady = true;
                    if (_me != null) _map.move(_me!, 14.5);
                  },
                ),
                children: [
                  TileLayer(
                    // Tiles oscuros gratuitos (sin API key)
                    urlTemplate:
                        'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
                    subdomains: const ['a', 'b', 'c', 'd'],
                    userAgentPackageName: 'com.example.vibepulse',
                  ),
                  MarkerLayer(
                    markers: [
                      // Marcadores de eventos
                      ..._events.map(
                        (e) => Marker(
                          point: e.position,
                          width: 40,
                          height: 40,
                          child: GestureDetector(
                            onTap: () => _map.move(e.position, 15.5),
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.card,
                                border: Border.all(
                                    color: e.trending
                                        ? AppColors.pink
                                        : AppColors.purple,
                                    width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: (e.trending
                                            ? AppColors.pink
                                            : AppColors.purple)
                                        .withOpacity(0.6),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                              child: Icon(Icons.music_note,
                                  size: 18,
                                  color: e.trending
                                      ? AppColors.pink
                                      : AppColors.purple),
                            ),
                          ),
                        ),
                      ),
                      // Mi ubicación
                      if (_me != null)
                        Marker(
                          point: _me!,
                          width: 28,
                          height: 28,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.cyan,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                    color: AppColors.cyan.withOpacity(0.7),
                                    blurRadius: 14),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SimpleAttributionWidget(
                    source: Text('© OpenStreetMap · CARTO',
                        style: TextStyle(fontSize: 9)),
                  ),
                ],
              ),
              Positioned(
                right: 10,
                top: 10,
                child: GestureDetector(
                  onTap: _recenter,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Icon(Icons.my_location,
                        size: 18, color: AppColors.cyan),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Secciones ----------
  Widget _sectionTitle(IconData icon, String title, {String? trailing}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.cyan),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 15)),
        ),
        if (trailing != null)
          Text(trailing,
              style: const TextStyle(color: AppColors.cyan, fontSize: 11)),
      ],
    );
  }

  Widget _featuredCard(EventModel e) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 120,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF3B1D8F), Color(0xFFEC4899), Color(0xFF22D3EE)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Stack(
              children: [
                const Center(
                    child: Icon(Icons.celebration,
                        size: 48, color: Colors.white54)),
                Positioned(
                  left: 10,
                  top: 10,
                  child: _badge('TENDENCIA', AppColors.pink),
                ),
                Positioned(
                  right: 10,
                  top: 10,
                  child: _badge(e.priceLabel, AppColors.cyan),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 17)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.place, size: 13, color: AppColors.cyan),
                    const SizedBox(width: 4),
                    Text(e.place,
                        style: const TextStyle(
                            color: AppColors.cyan, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.schedule,
                        size: 13, color: AppColors.textDim),
                    const SizedBox(width: 4),
                    Text(e.dateLabel,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(e.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.textDim, fontSize: 12)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.favorite_border,
                          color: Colors.white70),
                    ),
                    const Spacer(),
                    SizedBox(
                      height: 40,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: AppColors.gradient,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () {},
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.confirmation_number_outlined,
                              size: 16, color: Colors.white),
                          label: const Text('Ver Detalles',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700)),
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

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: color.withOpacity(0.9),
          borderRadius: BorderRadius.circular(8)),
      child: Text(text,
          style: const TextStyle(
              color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
    );
  }

  Widget _eventTile(EventModel e) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(colors: [
                AppColors.purple.withOpacity(0.7),
                AppColors.cyan.withOpacity(0.7),
              ]),
            ),
            child: const Icon(Icons.music_note, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.dateLabel,
                    style: const TextStyle(
                        color: AppColors.pink,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(e.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14)),
                const SizedBox(height: 2),
                Text(e.place,
                    style: const TextStyle(
                        color: AppColors.textDim, fontSize: 11)),
              ],
            ),
          ),
          Text(e.priceLabel,
              style: const TextStyle(
                  color: AppColors.cyan,
                  fontWeight: FontWeight.w800,
                  fontSize: 12)),
        ],
      ),
    );
  }

  // ---------- Barra inferior ----------
  Widget _bottomNav() {
    return BottomNavigationBar(
      currentIndex: _tab,
      onTap: (i) => setState(() => _tab = i),
      type: BottomNavigationBarType.fixed,
      backgroundColor: AppColors.card,
      selectedItemColor: AppColors.cyan,
      unselectedItemColor: AppColors.textDim,
      selectedFontSize: 10,
      unselectedFontSize: 10,
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.explore), label: 'Explorar'),
        BottomNavigationBarItem(icon: Icon(Icons.map_outlined), label: 'Mapa'),
        BottomNavigationBarItem(
            icon: Icon(Icons.favorite_border), label: 'Favoritos'),
        BottomNavigationBarItem(
            icon: Icon(Icons.confirmation_number_outlined), label: 'Tickets'),
        BottomNavigationBarItem(
            icon: Icon(Icons.person_outline), label: 'Perfil'),
      ],
    );
  }
}