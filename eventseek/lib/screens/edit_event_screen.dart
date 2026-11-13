import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/event.dart';
import '../services/event_service.dart';
import '../theme/app_theme.dart';
import '../utils/event_category_helper.dart';
import '../widgets/common_widgets.dart';

class EditEventScreen extends StatefulWidget {
  final EventModel event;

  const EditEventScreen({super.key, required this.event});

  @override
  State<EditEventScreen> createState() => _EditEventScreenState();
}

class _EditEventScreenState extends State<EditEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final _eventService = EventService();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _addressController;
  late final TextEditingController _priceController;

  late DateTime? _start;
  late DateTime? _end;
  late bool _free;
  late String _status;
  bool _saving = false;

  final _statuses = const [
    'publicado',
    'en curso',
    'finalizado',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    _nameController = TextEditingController(text: e.name);
    _descriptionController = TextEditingController(text: e.description);
    _addressController = TextEditingController(text: e.place);
    _free = e.price == 0;
    _priceController = TextEditingController(
      text: _free ? '' : e.price.toStringAsFixed(e.price % 1 == 0 ? 0 : 2),
    );
    _start = e.startDate;
    _end = e.endDate;
    _status = e.status.toLowerCase();
    if (!_statuses.contains(_status)) {
      _status = 'publicado';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime? initial) async {
    final now = DateTime.now();
    final base = initial ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(now.year - 1),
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

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final priceVal = _free
          ? 0.0
          : (double.tryParse(_priceController.text.replaceAll(',', '.')) ??
              widget.event.price);

      await _eventService.updateEventDetails(
        eventId: widget.event.id,
        name: _nameController.text,
        description: _descriptionController.text,
        address: _addressController.text,
        price: priceVal,
        start: _start,
        end: _end,
        status: _status,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('✓ Detalles del evento actualizados correctamente'),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Error al guardar cambios: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catColor = EventCategoryHelper.getColor(widget.event.category);
    final catIcon = EventCategoryHelper.getIcon(widget.event.category);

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
        title: const Text(
          'Editar Evento',
          style: TextStyle(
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
              // Badge de categoría
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: catColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: catColor.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(catIcon, color: catColor, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Categoría: ${widget.event.category}',
                            style: TextStyle(
                              color: catColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                          const Text(
                            'Modifica la descripción, horarios, precios y estado del evento',
                            style: TextStyle(
                              color: AppColors.textDim,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Tarjeta 1: Información Básica
              _cardSection(
                title: 'Información y Descripción',
                icon: Icons.edit_note,
                children: [
                  _compactField(
                    label: 'Nombre del evento',
                    controller: _nameController,
                    icon: Icons.title,
                    validator: (v) => (v == null || v.trim().length < 3)
                        ? 'Mínimo 3 caracteres'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  _compactField(
                    label: 'Descripción del evento',
                    controller: _descriptionController,
                    icon: Icons.notes,
                    maxLines: 4,
                    hint: 'Actualiza qué habrá, itinerario o recomendaciones...',
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'La descripción no puede estar vacía'
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Tarjeta 2: Estado del Evento (Apertura / En curso)
              _cardSection(
                title: 'Estado del Evento',
                icon: Icons.sync,
                children: [
                  const Text(
                    'Al cambiar el estado a "En curso" o modificar la descripción, los asistentes y usuarios con este evento en favoritos recibirán una notificación.',
                    style: TextStyle(color: AppColors.textDim, fontSize: 11),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: _statuses.map((status) {
                      final sel = status == _status;
                      Color chipColor = AppColors.purple;
                      if (status == 'en curso') chipColor = AppColors.cyan;
                      if (status == 'finalizado') chipColor = AppColors.textDim;

                      return ChoiceChip(
                        label: Text(
                          status == 'en curso'
                              ? '🟢 En curso / Abierto'
                              : status == 'finalizado'
                                  ? '⚪ Finalizado'
                                  : '🔵 Publicado',
                        ),
                        selected: sel,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _status = status),
                        labelStyle: TextStyle(
                          color: sel ? Colors.white : AppColors.textDim,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                        backgroundColor: AppColors.field,
                        selectedColor: chipColor.withOpacity(0.3),
                        side: BorderSide(
                          color: sel ? chipColor : AppColors.border,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Tarjeta 3: Horario y Lugar
              _cardSection(
                title: 'Horario y Ubicación',
                icon: Icons.schedule,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _dateTile(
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
                        child: _dateTile(
                          label: 'Término',
                          date: _end,
                          icon: Icons.schedule,
                          onTap: () async {
                            final d = await _pickDateTime(_end ?? _start);
                            if (d != null) setState(() => _end = d);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _compactField(
                    label: 'Dirección o nombre del lugar',
                    controller: _addressController,
                    icon: Icons.place_outlined,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Ingresa la dirección o lugar'
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Tarjeta 4: Precio
              _cardSection(
                title: 'Costo de Entrada',
                icon: Icons.payments_outlined,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _compactField(
                          label: 'Costo (MXN)',
                          controller: _priceController,
                          icon: Icons.attach_money,
                          enabled: !_free,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'))
                          ],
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
                              if (v) _priceController.clear();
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
          label: 'Guardar Cambios',
          loading: _saving,
          onPressed: _saveChanges,
        ),
      ),
    );
  }

  Widget _cardSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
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

  Widget _compactField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    int maxLines = 1,
    bool enabled = true,
    String? hint,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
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
          inputFormatters: inputFormatters,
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

  Widget _dateTile({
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
}
