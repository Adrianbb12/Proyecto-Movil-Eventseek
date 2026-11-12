import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/event_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// Revisa las fechas del evento; regresa el mensaje de error o null si son válidas.
String? validateSchedule(DateTime? start, DateTime? end, DateTime now) {
  if (start == null || end == null) return 'Elige inicio y término';
  if (!start.isAfter(now)) return 'El inicio debe ser en el futuro';
  if (!end.isAfter(start)) return 'El término debe ser después del inicio';
  return null;
}

/// Formulario para publicar un evento. Regresa `true` al publicarlo.
class CreateEventScreen extends StatefulWidget {
  final LatLng? me;

  const CreateEventScreen({super.key, this.me});

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  static const _fallback = LatLng(19.4326, -99.1332); // CDMX

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _address = TextEditingController();
  final _price = TextEditingController();
  final _eventService = EventService();

  List<Map<String, dynamic>> _categories = [];
  String? _categoriesError;
  int? _categoryId;
  DateTime? _start;
  DateTime? _end;
  bool _free = false;
  LatLng? _pin;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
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

  Future<void> _loadCategories() async {
    try {
      final rows = await _eventService.fetchCategories();
      if (!mounted) return;
      setState(() {
        _categories = rows;
        _categoriesError = null;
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
    return '${two(d.day)}/${two(d.month)}/${d.year} · ${two(d.hour)}:${two(d.minute)}';
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _publish() async {
    final formOk = _formKey.currentState!.validate();
    final problem = _categoryId == null
        ? 'Elige una categoría'
        : validateSchedule(_start, _end, DateTime.now()) ??
            (_pin == null ? 'Toca el mapa para marcar la ubicación' : null);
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
        categoryId: _categoryId!,
        position: _pin!,
        start: _start!,
        end: _end!,
        price: _free ? 0 : double.parse(_price.text.replaceAll(',', '.')),
      );
      if (!mounted) return;
      _toast('Evento publicado');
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
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Crear evento',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EventSeekField(
                  label: 'Nombre del evento',
                  hint: 'Ej. Noche de juegos de mesa',
                  icon: Icons.celebration_outlined,
                  controller: _name,
                  validator: (v) => (v == null || v.trim().length < 3)
                      ? 'Mínimo 3 caracteres'
                      : null,
                ),
                const SizedBox(height: 16),
                EventSeekField(
                  label: 'Descripción',
                  hint: '¿De qué trata? ¿Qué hay que llevar?',
                  icon: Icons.notes,
                  controller: _description,
                  maxLines: 3,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Agrega una descripción'
                      : null,
                ),
                const SizedBox(height: 18),
                _label(Icons.category_outlined, 'Categoría'),
                const SizedBox(height: 10),
                _categoryChips(),
                const SizedBox(height: 18),
                _label(Icons.schedule, 'Fecha y hora'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _dateButton('Inicio', _start, () async {
                        final d = await _pickDateTime(_start);
                        if (d != null) setState(() => _start = d);
                      }),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _dateButton('Término', _end, () async {
                        final d = await _pickDateTime(
                            _end ?? _start?.add(const Duration(hours: 3)));
                        if (d != null) setState(() => _end = d);
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _label(Icons.payments_outlined, 'Precio (MXN)'),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _price,
                        enabled: !_free,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
                        ],
                        validator: (v) {
                          if (_free) return null;
                          final n = double.tryParse(
                              (v ?? '').trim().replaceAll(',', '.'));
                          return n == null || n < 0
                              ? 'Precio no válido'
                              : null;
                        },
                        style: TextStyle(
                            color: _free ? AppColors.textDim : Colors.white,
                            fontSize: 14),
                        decoration: _inputDecoration('0.00'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: FilterChip(
                        label: const Text('Gratis'),
                        selected: _free,
                        onSelected: (v) => setState(() => _free = v),
                        showCheckmark: false,
                        labelStyle: TextStyle(
                            color: _free ? AppColors.cyan : Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                        backgroundColor: AppColors.field,
                        selectedColor: AppColors.cyan.withValues(alpha: 0.15),
                        side: BorderSide(
                            color: _free ? AppColors.cyan : AppColors.border),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                EventSeekField(
                  label: 'Dirección',
                  hint: 'Calle, número, colonia',
                  icon: Icons.place_outlined,
                  controller: _address,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Agrega la dirección'
                      : null,
                ),
                const SizedBox(height: 12),
                Text(
                    _pin == null
                        ? 'Toca el mapa para marcar dónde será'
                        : 'Ubicación marcada · toca otra vez para moverla',
                    style: TextStyle(
                        color: _pin == null ? AppColors.textDim : AppColors.cyan,
                        fontSize: 11)),
                const SizedBox(height: 8),
                _locationPicker(),
                const SizedBox(height: 24),
                GradientButton(
                    label: 'Publicar Evento',
                    loading: _saving,
                    onPressed: _publish),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.cyan),
        const SizedBox(width: 6),
        Text(text,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700)),
      ],
    );
  }

  Widget _categoryChips() {
    if (_categoriesError != null) {
      return Row(
        children: [
          Expanded(
            child: Text(_categoriesError!,
                style: const TextStyle(color: AppColors.pink, fontSize: 11)),
          ),
          TextButton(
              onPressed: _loadCategories, child: const Text('Reintentar')),
        ],
      );
    }
    if (_categories.isEmpty) {
      return const LinearProgressIndicator(minHeight: 2);
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _categories.map((c) {
        final id = (c['id'] as num).toInt();
        final sel = id == _categoryId;
        return ChoiceChip(
          label: Text(c['nombre'].toString()),
          selected: sel,
          onSelected: (_) => setState(() => _categoryId = id),
          showCheckmark: false,
          labelStyle: TextStyle(
              color: sel ? AppColors.cyan : Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600),
          backgroundColor: AppColors.field,
          selectedColor: AppColors.cyan.withValues(alpha: 0.15),
          side: BorderSide(color: sel ? AppColors.cyan : AppColors.border),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        );
      }).toList(),
    );
  }

  Widget _dateButton(String label, DateTime? value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.field,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: value == null ? AppColors.border : AppColors.purple),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style:
                    const TextStyle(color: AppColors.textDim, fontSize: 10)),
            const SizedBox(height: 4),
            Text(value == null ? 'Elegir' : _fmt(value),
                style: TextStyle(
                    color: value == null ? AppColors.textDim : Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textDim, fontSize: 13),
      prefixText: '\$ ',
      filled: true,
      fillColor: _free ? AppColors.bg : AppColors.field,
      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      border: border(AppColors.border),
      enabledBorder: border(AppColors.border),
      disabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.purple, 1.4),
      errorBorder: border(AppColors.pink),
      focusedErrorBorder: border(AppColors.pink, 1.4),
    );
  }

  Widget _locationPicker() {
    return SizedBox(
      height: 220,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: FlutterMap(
          options: MapOptions(
            initialCenter: widget.me ?? _fallback,
            initialZoom: 15,
            onTap: (_, point) => setState(() => _pin = point),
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
                    width: 40,
                    height: 40,
                    alignment: Alignment.topCenter,
                    child: const Icon(Icons.location_on,
                        size: 40, color: AppColors.pink),
                  ),
                ],
              ),
            const SimpleAttributionWidget(
              source: Text('© OpenStreetMap', style: TextStyle(fontSize: 9)),
            ),
          ],
        ),
      ),
    );
  }
}
