import 'package:eventseek/models/event.dart';
import 'package:eventseek/models/event_filters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

EventModel _event({double price = 100, String category = 'Fiestas'}) =>
    EventModel(
      id: '1',
      name: 'Evento',
      description: '',
      place: '',
      dateLabel: '',
      priceLabel: '',
      price: price,
      category: category,
      // ~11 km al norte de `me`
      position: const LatLng(19.53, -99.1332),
    );

void main() {
  const me = LatLng(19.4326, -99.1332);

  test('sin filtros todo pasa', () {
    expect(const EventFilters().isActive, isFalse);
    expect(const EventFilters().matches(_event(), me), isTrue);
  });

  test('tipo de evento', () {
    const f = EventFilters(types: {'Deportes'});
    expect(f.matches(_event(category: 'Deportes'), me), isTrue);
    expect(f.matches(_event(category: 'Fiestas'), me), isFalse);
  });

  test('precio min/max y gratis ignora el rango', () {
    const range = EventFilters(minPrice: 50, maxPrice: 150);
    expect(range.matches(_event(price: 100), me), isTrue);
    expect(range.matches(_event(price: 200), me), isFalse);
    expect(range.matches(_event(price: 0), me), isFalse);

    const free = EventFilters(freeOnly: true, minPrice: 50);
    expect(free.matches(_event(price: 0), me), isTrue);
    expect(free.matches(_event(price: 100), me), isFalse);
  });

  test('distancia, y sin ubicación no filtra', () {
    const near = EventFilters(distanceKm: 5);
    expect(near.matches(_event(), me), isFalse);
    expect(near.matches(_event(), null), isTrue);
    expect(const EventFilters(distanceKm: 20).matches(_event(), me), isTrue);
  });
}
