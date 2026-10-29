import 'package:latlong2/latlong.dart';

class EventModel {
  final String id;
  final String name;
  final String description;
  final String place;
  final String dateLabel;
  final String priceLabel;
  final double price;
  final String category;
  final LatLng position;
  final bool trending;

  const EventModel({
    required this.id,
    required this.name,
    required this.description,
    required this.place,
    required this.dateLabel,
    required this.priceLabel,
    required this.price,
    required this.category,
    required this.position,
    this.trending = false,
  });
}