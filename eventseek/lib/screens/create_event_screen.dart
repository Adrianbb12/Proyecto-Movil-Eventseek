import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/event.dart';
import '../services/event_service.dart';
import '../services/geocode_service.dart';
import '../theme/app_theme.dart';
import '../utils/event_category_helper.dart';
import '../widgets/common_widgets.dart';

/// Revisa las fechas del evento; regresa el mensaje de error o null si son válidas.
String? validateSchedule(DateTime? start, DateTime? end, DateTime now) {
  if (start == null || end == null) return 'Elige inicio y término';
  if (!start.isAfter(now.subtract(const Duration(minutes: 5)))) {
    return 'El inicio debe ser en el futuro';
  }
  if (!end.isAfter(start)) return 'El término debe ser después del inicio';
  return null;
}

/// Formulario para publicar o reutilizar un evento con mapa protagónico y detección automática de dirección.
class CreateEventScreen extends StatefulWidget {
  final LatLng? me;
  final EventModel? initialEvent;

  const CreateEventScreen({super.key, this.me, this.initialEvent});

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  static const _slp = LatLng(22.1565, -100.9855); // San Luis Potosí
  static const _valles = LatLng(21.9897, -99.0142); // Ciudad Valles, SLP
  static const _slpaz = LatLng(21.2975, -100.5167); // San Luis de la Paz, Guanajuato
  static const _cdmx = LatLng(19.4326, -99.1332); // CDMX

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _address = TextEditingController();
  final _price = TextEditingController();
  final _eventService = EventService();
  final _mapController = MapController();

  List<Map<String, dynamic>> _categories = [];
  String? _categoriesError;
  String? _selectedCategory;
  int? _categoryId;
  DateTime? _start;
  DateTime? _end;
  bool _free = false;
  LatLng? _pin;
  bool _saving = false;
  bool _isGeocoding = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();

    if (widget.initialEvent != null) {
      final ev = widget.initialEvent!;
      _name.text = ev.name;
      _description.text = ev.description;
      _address.text = ev.place;
      _free = ev.price == 0;
      _price.text = _free ? '' : ev.price.toStringAsFixed(ev.price % 1 == 0 ? 0 : 2);
      _selectedCategory = ev.category;
      _pin = ev.position;

      // Seleccionar automáticamente la fecha del día de hoy
      final origStart = ev.startDate;
      int startHour = origStart != null ? origStart.hour : (now.hour + 1);
      int startMinute = origStart != null ? origStart.minute : 0;

      var defaultStart = DateTime(now.year, now.month, now.day, startHour, startMinute);
      if (defaultStart.isBefore(now)) {
        // Si la hora ya pasó en el día de hoy, programar para la próxima hora
        defaultStart = DateTime(now.year, now.month, now.day, now.hour + 1, 0);
      }

      final duration = (ev.startDate != null && ev.endDate != null)
          ? ev.endDate!.difference(ev.startDate!)
          : const Duration(hours: 3);

      _start = defaultStart;
      _end = defaultStart.add(duration > Duration.zero ? duration : const Duration(hours: 3));
    } else {
      // Estado de creación original: fecha del día de hoy preseleccionada automáticamente
      final defaultStart = DateTime(now.year, now.month, now.day, now.hour + 1, 0);
      _start = defaultStart;
      _end = defaultStart.add(const Duration(hours: 3));
    }

    _loadCategories();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _address.dispose();
    _price.dispose();
    super.dispose();
  }

  String get _selectedCategoryName {
    if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
      return _selectedCategory!;
    }
    if (_categories.isNotEmpty) {
      return _categories.first['nombre']?.toString() ?? 'General';
    }
    return 'General';
  }

  Future<void> _loadCategories() async {
    try {
      final rows = await _eventService.fetchCategories();
      if (!mounted) return;
      setState(() {
        _categories = rows;
        _categoriesError = null;
        if (rows.isNotEmpty && _selectedCategory == null) {
          _selectedCategory = rows.first['nombre']?.toString();
          _categoryId = (rows.first['id'] as num).toInt();
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _categoriesError = 'No se pudieron cargar: $error');
    }
  }

  Future<DateTime?> _pickDateTime(DateTime? initial) async {
    final now = DateTime.now();
    final base = initial ?? now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  static String _fmt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} · ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _detectAddressFromPin(LatLng point) async {
    setState(() => _isGeocoding = true);
    try {
      final res = await GeocodeService.reverseGeocode(
        point.latitude,
        point.longitude,
      );
      if (!mounted) return;
      if (res != null && res.formattedAddress.isNotEmpty) {
        setState(() {
          _address.text = res.formattedAddress;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isGeocoding = false);
    }
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(text),
      ),
    );
  }

  Future<void> _publish() async {
    final formOk = _formKey.currentState!.validate();
    final problem = (_categoryId == null && _selectedCategory == null)
        ? 'Elige una categoría'
        : validateSchedule(_start, _end, DateTime.now()) ??
            (_pin == null ? 'Toca el mapa para marcar la ubicación del evento' : null);

    if (!formOk || problem != null) {
      if (problem != null) _toast(problem);
      return;
    }

    setState(() => _saving = true);
    try {
      await _eventService.createEvent(
        name: _name.text,
        description: _description.text,
        address: _address.text,
        categoryId: _categoryId ?? 1,
        categoryName: _selectedCategoryName,
        position: _pin!,
        start: _start!,
        end: _end!,
        price: _free ? 0 : double.parse(_price.text.replaceAll(',', '.')),
      );
      if (!mounted) return;
      _toast(widget.initialEvent != null
          ? '🎉 Evento reutilizado y publicado exitosamente'
          : '🎉 Evento publicado exitosamente');
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      _toast('No se pudo publicar: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.initialEvent != null ? 'Reutilizar Evento' : 'Crear Evento',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              // Sección 1: Datos Principales (Compacto)
              _cardSection(
                title: 'Información del Evento',
                icon: Icons.celebration_outlined,
                children: [
                  _compactTextField(
                    label: 'Nombre del evento',
                    hint: 'Ej. Noche de fiesta neón o torneo',
                    controller: _name,
                    icon: Icons.title,
                    validator: (v) => (v == null || v.trim().length < 3)
                        ? 'Mínimo 3 caracteres'
                        : null,
                  ),
                  const SizedBox(height: 12),

                  // Categorías en listado horizontal deslizable
                  const Text(
                    'Categoría',
                    style: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _categoryHorizontalList(),
                  const SizedBox(height: 12),

                  _compactTextField(
                    label: 'Descripción breve',
                    hint: '¿De qué trata? ¿Qué ambiente habrá?',
                    controller: _description,
                    icon: Icons.notes,
                    maxLines: 2,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Agrega una breve descripción'
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Sección 2: Horarios y Precio (Fila compacta)
              _cardSection(
                title: 'Horario y Costo',
                icon: Icons.access_time,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _compactDateTile(
                          label: 'Inicio',
                          date: _start,
                          icon: Icons.calendar_today,
                          onTap: () async {
                            final d = await _pickDateTime(_start);
                            if (d != null) setState(() => _start = d);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _compactDateTile(
                          label: 'Término',
                          date: _end,
                          icon: Icons.schedule,
                          onTap: () async {
                            final d = await _pickDateTime(
                              _end ?? _start?.add(const Duration(hours: 3)),
                            );
                            if (d != null) setState(() => _end = d);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Fila de Precio + Switch/Chip Gratis
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: _compactTextField(
                          label: 'Costo (MXN)',
                          hint: _free ? '0.00 (Gratis)' : '150.00',
                          controller: _price,
                          icon: Icons.payments_outlined,
                          enabled: !_free,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          validator: (v) {
                            if (_free) return null;
                            final n = double.tryParse(
                                (v ?? '').trim().replaceAll(',', '.'));
                            return n == null || n < 0
                                ? 'Precio inválido'
                                : null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: ChoiceChip(
                          label: const Text('Gratis'),
                          selected: _free,
                          showCheckmark: false,
                          onSelected: (v) {
                            setState(() {
                              _free = v;
                              if (v) _price.clear();
                            });
                          },
                          labelStyle: TextStyle(
                            color: _free ? AppColors.cyan : Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                          backgroundColor: AppColors.field,
                          selectedColor: AppColors.cyan.withOpacity(0.18),
                          side: BorderSide(
                            color: _free ? AppColors.cyan : AppColors.border,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Sección 3: Ubicación y Mapa Protagónico
              _cardSection(
                title: 'Ubicación y Mapa',
                icon: Icons.place,
                children: [
                  _compactTextField(
                    label: 'Dirección (Calle, número y colonia)',
                    hint: 'Toca el mapa para autodetectar o edita aquí...',
                    controller: _address,
                    icon: Icons.place_outlined,
                    trailing: _isGeocoding
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.cyan,
                              ),
                            ),
                          )
                        : const Icon(
                            Icons.edit_note,
                            size: 18,
                            color: AppColors.textDim,
                          ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Toca el mapa para marcar y detectar la dirección'
                        : null,
                  ),
                  if (_isGeocoding) ...[
                    const SizedBox(height: 5),
                    const Row(
                      children: [
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: AppColors.cyan,
                          ),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Identificando calle, número y colonia desde el mapa...',
                          style: TextStyle(
                            color: AppColors.cyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ] else if (_address.text.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    const Row(
                      children: [
                        Icon(Icons.check_circle_outline, size: 13, color: AppColors.cyan),
                        SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Dirección detectada. Puedes editar libremente para corregir o agregar detalles.',
                            style: TextStyle(color: AppColors.textDim, fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),

                  // Accesos rápidos para centrar el mapa (ciudades mexicanas)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        const Text(
                          'Centrar en:',
                          style: TextStyle(color: AppColors.textDim, fontSize: 11),
                        ),
                        const SizedBox(width: 6),
                        _quickCityChip('San Luis Potosí', _slp),
                        const SizedBox(width: 6),
                        _quickCityChip('Cd. Valles', _valles),
                        const SizedBox(width: 6),
                        _quickCityChip('San Luis de la Paz', _slpaz),
                        const SizedBox(width: 6),
                        _quickCityChip('CDMX', _cdmx),
                        if (widget.me != null) ...[
                          const SizedBox(width: 6),
                          _quickCityChip('Mi GPS', widget.me!),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // MAPA GRANDE Y VISUALMENTE PROTAGÓNICO
                  _prominentMapPicker(),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        decoration: const BoxDecoration(
          color: AppColors.card,
          border: Border(
            top: BorderSide(color: AppColors.border, width: 1),
          ),
        ),
        child: GradientButton(
          label: 'Publicar Evento',
          loading: _saving,
          onPressed: _publish,
        ),
      ),
    );
  }

  // ---------- Tarjeta Contenedora de Sección ----------
  Widget _cardSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.cyan),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  // ---------- Campo de Texto Compacto ----------
  Widget _compactTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    int maxLines = 1,
    bool enabled = true,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    Widget? trailing,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textDim,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          enabled: enabled,
          keyboardType: keyboardType,
          validator: validator,
          style: TextStyle(
            color: enabled ? Colors.white : AppColors.textDim,
            fontSize: 13,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                const TextStyle(color: AppColors.textDim, fontSize: 12),
            prefixIcon: Icon(icon, size: 16, color: AppColors.textDim),
            suffixIcon: trailing,
            filled: true,
            fillColor: enabled ? AppColors.field : AppColors.bg,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: AppColors.purple, width: 1.3),
            ),
          ),
        ),
      ],
    );
  }

  // ---------- Lista Horizontal de Categorías con Íconos ----------
  Widget _categoryHorizontalList() {
    if (_categoriesError != null) {
      return Text(_categoriesError!,
          style: const TextStyle(color: AppColors.pink, fontSize: 11));
    }
    if (_categories.isEmpty) {
      return const SizedBox(
        height: 36,
        child: Center(
            child: CircularProgressIndicator(
                strokeWidth: 2, color: AppColors.cyan)),
      );
    }

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final c = _categories[i];
          final id = (c['id'] as num).toInt();
          final name = c['nombre'].toString();
          final sel = name.toLowerCase().trim() == _selectedCategoryName.toLowerCase().trim();
          final catIcon = EventCategoryHelper.getIcon(name);

          return ChoiceChip(
            avatar: Icon(
              catIcon,
              size: 14,
              color: sel ? Colors.white : AppColors.textDim,
            ),
            label: Text(name),
            selected: sel,
            showCheckmark: false,
            onSelected: (_) => setState(() {
              _selectedCategory = name;
              _categoryId = id;
            }),
            labelStyle: TextStyle(
              color: sel ? Colors.white : AppColors.textDim,
              fontSize: 11,
              fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
            ),
            backgroundColor: AppColors.field,
            selectedColor: const Color(0xFFF97316),
            side: BorderSide(
              color: sel ? const Color(0xFFF97316) : AppColors.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          );
        },
      ),
    );
  }

  // ---------- Selector Compacto de Fecha/Hora ----------
  Widget _compactDateTile({
    required String label,
    required DateTime? date,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.field,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: date != null ? AppColors.purple : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.cyan),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.textDim,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    date != null ? _fmt(date) : 'Seleccionar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: date != null ? Colors.white : AppColors.textDim,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Chip Rápido para centrar Mapa ----------
  Widget _quickCityChip(String label, LatLng coords) {
    return InkWell(
      onTap: () => _mapController.move(coords, 14.5),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.field,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.cyan,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // ---------- MAPA PROTAGÓNICO Y ELEGANTE ----------
  Widget _prominentMapPicker() {
    final catName = _selectedCategoryName;
    final catIcon = EventCategoryHelper.getIcon(catName);
    final catColor = EventCategoryHelper.getColor(catName);

    return Container(
      height: 330, // Mucho más amplio y cómodo para tocar
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _pin != null ? catColor.withOpacity(0.6) : AppColors.border,
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _pin ?? widget.me ?? _slp,
              initialZoom: 14.5,
              onTap: (_, point) {
                setState(() => _pin = point);
                _detectAddressFromPin(point);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.eventseek',
                tileBuilder: darkModeTileBuilder,
              ),
              if (_pin != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _pin!,
                      width: 50,
                      height: 50,
                      alignment: Alignment.center,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.card,
                          border: Border.all(color: catColor, width: 2.5),
                          boxShadow: [
                            BoxShadow(
                              color: catColor.withOpacity(0.65),
                              blurRadius: 14,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Icon(catIcon, color: catColor, size: 24),
                      ),
                    ),
                  ],
                ),
              const SimpleAttributionWidget(
                source: Text('© OpenStreetMap', style: TextStyle(fontSize: 8)),
              ),
            ],
          ),

          // Badge flotante superior de instrucción
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white24),
              ),
              child: Row(
                children: [
                  Icon(
                    _pin == null
                        ? Icons.touch_app
                        : Icons.check_circle_outline,
                    size: 15,
                    color: _pin == null ? AppColors.cyan : Colors.greenAccent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _pin == null
                          ? 'Toca cualquier punto del mapa para colocar el pin'
                          : 'Ubicación seleccionada (Toca para mover el pin)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Botón flotante para recentrar en el pin si existe
          if (_pin != null)
            Positioned(
              right: 10,
              bottom: 10,
              child: GestureDetector(
                onTap: () => _mapController.move(_pin!, 15.5),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    shape: BoxShape.circle,
                    border: Border.all(color: catColor, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Icon(Icons.my_location, size: 18, color: catColor),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
