import 'package:latlong2/latlong.dart';

import 'event.dart';

/// Filtros del mapa. Precio en la moneda de cada evento (no se convierte).
class EventFilters {
  /// Tope del slider; en este valor la distancia no filtra ("Sin límite").
  static const maxDistanceKm = 50.0;

  final double distanceKm;
  final double? minPrice;
  final double? maxPrice;
  final bool freeOnly;
  final Set<String> types;

  const EventFilters({
    this.distanceKm = maxDistanceKm,
    this.minPrice,
    this.maxPrice,
    this.freeOnly = false,
    this.types = const {},
  });

  bool get isActive =>
      distanceKm < maxDistanceKm ||
      minPrice != null ||
      maxPrice != null ||
      freeOnly ||
      types.isNotEmpty;

  EventFilters withTypes(Set<String> types) => EventFilters(
        distanceKm: distanceKm,
        minPrice: minPrice,
        maxPrice: maxPrice,
        freeOnly: freeOnly,
        types: types,
      );

  /// Sin ubicación ([me] null) la distancia no se aplica.
  bool matches(EventModel e, LatLng? me) {
    if (types.isNotEmpty && !types.contains(e.category)) return false;
    if (freeOnly) {
      if (e.price != 0) return false;
    } else {
      if (minPrice != null && e.price < minPrice!) return false;
      if (maxPrice != null && e.price > maxPrice!) return false;
    }
    if (me != null &&
        distanceKm < maxDistanceKm &&
        const Distance()(me, e.position) > distanceKm * 1000) {
      return false;
    }
    return true;
  }
}
