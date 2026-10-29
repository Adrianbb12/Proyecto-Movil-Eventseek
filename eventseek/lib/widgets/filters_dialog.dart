import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/event_filters.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// Muestra el panel de filtros sobre la pantalla desenfocada.
/// Regresa los filtros nuevos, o null si se cerró sin aplicar.
Future<EventFilters?> showFiltersDialog(
  BuildContext context, {
  required EventFilters current,
  required List<String> categories,
  required bool hasLocation,
}) {
  return showGeneralDialog<EventFilters>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar filtros',
    barrierColor: Colors.black38,
    transitionDuration: const Duration(milliseconds: 200),
    transitionBuilder: (_, anim, _, child) =>
        FadeTransition(opacity: anim, child: child),
    pageBuilder: (_, _, _) => BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: Center(
        child: _FiltersPanel(
          current: current,
          categories: categories,
          hasLocation: hasLocation,
        ),
      ),
    ),
  );
}

class _FiltersPanel extends StatefulWidget {
  final EventFilters current;
  final List<String> categories;
  final bool hasLocation;

  const _FiltersPanel({
    required this.current,
    required this.categories,
    required this.hasLocation,
  });

  @override
  State<_FiltersPanel> createState() => _FiltersPanelState();
}

class _FiltersPanelState extends State<_FiltersPanel> {
  late double _distance = widget.current.distanceKm;
  late bool _free = widget.current.freeOnly;
  late final Set<String> _types = {...widget.current.types};
  late final _min = TextEditingController(text: _fmt(widget.current.minPrice));
  late final _max = TextEditingController(text: _fmt(widget.current.maxPrice));

  static String _fmt(double? v) =>
      v == null ? '' : v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

  static double? _parse(String s) =>
      double.tryParse(s.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _clear() {
    setState(() {
      _distance = EventFilters.maxDistanceKm;
      _free = false;
      _types.clear();
      _min.clear();
      _max.clear();
    });
  }

  void _apply() {
    Navigator.of(context).pop(EventFilters(
      distanceKm: _distance,
      minPrice: _free ? null : _parse(_min.text),
      maxPrice: _free ? null : _parse(_max.text),
      freeOnly: _free,
      types: _types,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final unlimited = _distance >= EventFilters.maxDistanceKm;

    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 340,
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Filtros',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: AppColors.textDim),
                  ),
                ],
              ),
              _label(Icons.social_distance_outlined, 'Distancia',
                  trailing: unlimited
                      ? 'Sin límite'
                      : 'Hasta ${_distance.round()} km'),
              Slider(
                value: _distance,
                min: 1,
                max: EventFilters.maxDistanceKm,
                divisions: 49,
                activeColor: AppColors.cyan,
                onChanged: (v) => setState(() => _distance = v),
              ),
              if (!widget.hasLocation)
                const Text('Activa tu ubicación para filtrar por distancia.',
                    style: TextStyle(color: AppColors.pink, fontSize: 10)),
              const SizedBox(height: 12),
              _label(Icons.payments_outlined, 'Precio'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _priceField(_min, 'Mín')),
                  const SizedBox(width: 8),
                  Expanded(child: _priceField(_max, 'Máx')),
                  const SizedBox(width: 8),
                  FilterChip(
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
                ],
              ),
              const SizedBox(height: 16),
              _label(Icons.category_outlined, 'Tipo de evento'),
              const SizedBox(height: 4),
              if (widget.categories.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('No hay categorías disponibles.',
                      style: TextStyle(color: AppColors.textDim, fontSize: 12)),
                ),
              ...widget.categories.map((c) => CheckboxListTile(
                    value: _types.contains(c),
                    onChanged: (v) => setState(
                        () => v == true ? _types.add(c) : _types.remove(c)),
                    title: Text(c,
                        style:
                            const TextStyle(color: Colors.white, fontSize: 13)),
                    activeColor: AppColors.cyan,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                  )),
              const SizedBox(height: 16),
              Row(
                children: [
                  TextButton(
                    onPressed: _clear,
                    child: const Text('Limpiar',
                        style: TextStyle(color: AppColors.textDim)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                      child: GradientButton(label: 'Aplicar', onPressed: _apply)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(IconData icon, String text, {String? trailing}) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.cyan),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ),
        if (trailing != null)
          Text(trailing,
              style: const TextStyle(color: AppColors.cyan, fontSize: 11)),
      ],
    );
  }

  Widget _priceField(TextEditingController controller, String hint) {
    return TextField(
      controller: controller,
      enabled: !_free,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      style: TextStyle(
          color: _free ? AppColors.textDim : Colors.white, fontSize: 13),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.textDim, fontSize: 12),
        prefixText: '\$ ',
        isDense: true,
        filled: true,
        fillColor: _free ? AppColors.bg : AppColors.field,
        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.purple, width: 1.3),
        ),
      ),
    );
  }
}
