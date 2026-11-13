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
  final DateTime? startDate;
  final DateTime? endDate;
  final String status;
  final int? capacity;
  final String? creatorId;
  final bool isFavorite;
  final bool isAttending;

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
    this.startDate,
    this.endDate,
    this.status = 'publicado',
    this.capacity,
    this.creatorId,
    this.isFavorite = false,
    this.isAttending = false,
  });

  /// Indica si el evento ya concluyó
  bool get isPast {
    final now = DateTime.now();
    if (endDate != null) {
      return endDate!.isBefore(now);
    }
    if (startDate != null) {
      return startDate!.isBefore(now);
    }
    return false;
  }

  /// Indica si el evento está a punto de comenzar (dentro de las próximas 2 horas)
  bool get isStartingSoon {
    if (startDate == null) return false;
    final now = DateTime.now();
    final diff = startDate!.difference(now);
    return !diff.isNegative && diff.inMinutes <= 120 && diff.inMinutes > 0;
  }

  /// Indica si el evento está abierto o en curso actualmente
  bool get isOpenNow {
    final s = status.trim().toLowerCase();
    if (s == 'en curso' || s == 'abierto' || s == 'en progreso') return true;
    final now = DateTime.now();
    if (startDate != null && endDate != null) {
      return now.isAfter(startDate!) && now.isBefore(endDate!);
    }
    return false;
  }

  EventModel copyWith({
    String? id,
    String? name,
    String? description,
    String? place,
    String? dateLabel,
    String? priceLabel,
    double? price,
    String? category,
    LatLng? position,
    bool? trending,
    DateTime? startDate,
    DateTime? endDate,
    String? status,
    int? capacity,
    String? creatorId,
    bool? isFavorite,
    bool? isAttending,
  }) {
    return EventModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      place: place ?? this.place,
      dateLabel: dateLabel ?? this.dateLabel,
      priceLabel: priceLabel ?? this.priceLabel,
      price: price ?? this.price,
      category: category ?? this.category,
      position: position ?? this.position,
      trending: trending ?? this.trending,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      capacity: capacity ?? this.capacity,
      creatorId: creatorId ?? this.creatorId,
      isFavorite: isFavorite ?? this.isFavorite,
      isAttending: isAttending ?? this.isAttending,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EventModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
