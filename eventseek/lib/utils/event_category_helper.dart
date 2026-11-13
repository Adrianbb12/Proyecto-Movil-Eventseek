import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AppCategories {
  /// Lista canónica de categorías para eventos (usada en creación y consistencia)
  static const List<String> list = [
    'Fiestas',
    'Música',
    'Deportes',
    'Convenciones',
    'Juegos de mesa',
    'Gastronomía',
    'Arte',
  ];

  /// Chips para la barra de filtros en la pantalla de exploración
  static const List<String> exploreFilterChips = [
    'Todos',
    'Destacados',
    'Fiestas',
    'Música',
    'Deportes',
    'Convenciones',
    'Juegos de mesa',
    'Gastronomía',
    'Arte',
  ];
}

class EventCategoryHelper {
  /// Devuelve un icono alusivo al tipo / categoría de evento
  static IconData getIcon(String category) {
    final cat = category.toLowerCase();

    // Fiestas / Vida nocturna / Antros
    if (cat.contains('fiesta') ||
        cat.contains('party') ||
        cat.contains('antro') ||
        cat.contains('bar') ||
        cat.contains('nocturna') ||
        cat.contains('club')) {
      return Icons.celebration;
    }

    // Música / Conciertos / Festivales
    if (cat.contains('música') ||
        cat.contains('musica') ||
        cat.contains('concierto') ||
        cat.contains('rock') ||
        cat.contains('dj') ||
        cat.contains('banda') ||
        cat.contains('festival')) {
      return Icons.music_note;
    }

    // Deportes / Fitness / Aire libre
    if (cat.contains('deporte') ||
        cat.contains('futbol') ||
        cat.contains('fútbol') ||
        cat.contains('fitness') ||
        cat.contains('carrera') ||
        cat.contains('maraton') ||
        cat.contains('gym') ||
        cat.contains('basket')) {
      return Icons.sports_soccer;
    }

    // Convenciones / Negocios / Conferencias
    if (cat.contains('convenci') ||
        cat.contains('conferencia') ||
        cat.contains('expo') ||
        cat.contains('networking') ||
        cat.contains('charla') ||
        cat.contains('congreso') ||
        cat.contains('negocio')) {
      return Icons.business_center;
    }

    // Juegos de mesa / Gaming / Torneos
    if (cat.contains('juego') ||
        cat.contains('gaming') ||
        cat.contains('mesa') ||
        cat.contains('videojuego') ||
        cat.contains('gamer') ||
        cat.contains('torneo')) {
      return Icons.sports_esports;
    }

    // Gastronomía / Comida / Cerveza / Vino
    if (cat.contains('comida') ||
        cat.contains('gastro') ||
        cat.contains('food') ||
        cat.contains('restaurante') ||
        cat.contains('vino') ||
        cat.contains('cerveza') ||
        cat.contains('cata')) {
      return Icons.restaurant;
    }

    // Arte / Cultura / Teatro / Cine / Museos
    if (cat.contains('arte') ||
        cat.contains('cultura') ||
        cat.contains('teatro') ||
        cat.contains('cine') ||
        cat.contains('museo') ||
        cat.contains('danza') ||
        cat.contains('fotograf')) {
      return Icons.theater_comedy;
    }

    // Tecnología / Innovación / Ciencia
    if (cat.contains('tecno') ||
        cat.contains('ciencia') ||
        cat.contains('software') ||
        cat.contains('hackathon')) {
      return Icons.lightbulb_outline;
    }

    // Categoría general o por defecto
    return Icons.local_activity;
  }

  /// Devuelve un color característico para la categoría
  static Color getColor(String category) {
    final cat = category.toLowerCase();
    if (cat.contains('fiesta') || cat.contains('party') || cat.contains('antro')) {
      return AppColors.pink; // Rosa fiesta
    }
    if (cat.contains('música') || cat.contains('musica') || cat.contains('concierto')) {
      return const Color(0xFF8B5CF6); // Morado música
    }
    if (cat.contains('deporte') || cat.contains('fitness')) {
      return const Color(0xFF10B981); // Verde deporte
    }
    if (cat.contains('convenci') || cat.contains('conferencia')) {
      return const Color(0xFFF59E0B); // Ámbar convenciones
    }
    if (cat.contains('juego') || cat.contains('gaming')) {
      return const Color(0xFF06B6D4); // Cyan gaming
    }
    if (cat.contains('comida') || cat.contains('gastro')) {
      return const Color(0xFFF97316); // Naranja comida
    }
    if (cat.contains('arte') || cat.contains('cultura')) {
      return const Color(0xFFEC4899); // Magenta arte
    }
    return AppColors.purple;
  }

  /// Devuelve un gradiente característico para tarjetas y miniaturas
  static List<Color> getGradient(String category) {
    final base = getColor(category);
    return [
      base.withOpacity(0.85),
      AppColors.purple.withOpacity(0.7),
      AppColors.cyan.withOpacity(0.6),
    ];
  }

  // Alias compatibles para ergonomía
  static IconData categoryIcon(String category) => getIcon(category);
  static Color categoryColor(String category) => getColor(category);
  static List<Color> categoryGradient(String category) => getGradient(category);
}
