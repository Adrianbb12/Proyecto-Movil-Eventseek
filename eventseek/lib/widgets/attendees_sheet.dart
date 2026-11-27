import 'package:flutter/material.dart';

import '../models/event.dart';
import '../services/event_service.dart';
import '../theme/app_theme.dart';

class AttendeesSheet extends StatefulWidget {
  final EventModel event;

  const AttendeesSheet({super.key, required this.event});

  static Future<void> show(BuildContext context, EventModel event) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AttendeesSheet(event: event),
    );
  }

  @override
  State<AttendeesSheet> createState() => _AttendeesSheetState();
}

class _AttendeesSheetState extends State<AttendeesSheet> {
  final _eventService = EventService();
  List<Map<String, dynamic>> _attendees = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAttendees();
  }

  Future<void> _loadAttendees() async {
    setState(() => _loading = true);
    final attendees = await _eventService.fetchEventAttendees(widget.event.id);
    if (!mounted) return;
    setState(() {
      _attendees = attendees;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: AppColors.border, width: 1.5),
            ),
          ),
          child: Column(
            children: [
              // Indicador de arrastre
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Encabezado
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.people_alt,
                          color: AppColors.cyan, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Asistentes Confirmados',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                          Text(
                            widget.event.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textDim,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.cyan.withOpacity(0.4)),
                      ),
                      child: Text(
                        '${_attendees.length}',
                        style: const TextStyle(
                          color: AppColors.cyan,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: AppColors.border, height: 1),

              // Lista o estado vacío
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _attendees.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      color: AppColors.field,
                                      shape: BoxShape.circle,
                                      border:
                                          Border.all(color: AppColors.border),
                                    ),
                                    child: const Icon(
                                      Icons.person_off_outlined,
                                      size: 32,
                                      color: AppColors.textDim,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  const Text(
                                    'Sin asistentes confirmados aún',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Cuando los usuarios pulsen "Asistiré" en tu evento, aparecerán listados aquí.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.textDim,
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            itemCount: _attendees.length,
                            separatorBuilder: (_, __) =>
                                const Divider(color: AppColors.border, height: 1),
                            itemBuilder: (context, index) {
                              final attendee = _attendees[index];
                              return _AttendeeTile(attendee: attendee);
                            },
                          ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AttendeeTile extends StatelessWidget {
  final Map<String, dynamic> attendee;

  const _AttendeeTile({required this.attendee});

  @override
  Widget build(BuildContext context) {
    final name = attendee['name']?.toString() ?? 'Usuario';
    final email = attendee['email']?.toString() ?? '';
    final city = attendee['city']?.toString() ?? '';
    final confirmedAt = attendee['confirmedAt'] as DateTime?;

    final initials = name.trim().isNotEmpty
        ? name
            .trim()
            .split(' ')
            .take(2)
            .map((part) => part.isNotEmpty ? part[0].toUpperCase() : '')
            .join()
        : 'U';

    String dateStr = '';
    if (confirmedAt != null) {
      dateStr =
          'Confirmó ${confirmedAt.day.toString().padLeft(2, '0')}/${confirmedAt.month.toString().padLeft(2, '0')}';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          // Avatar con degradado e iniciales
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              gradient: AppColors.gradient,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Nombre y ciudad/email
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (city.isNotEmpty) ...[
                      const Icon(Icons.place_outlined,
                          size: 12, color: AppColors.textDim),
                      const SizedBox(width: 3),
                      Text(
                        city,
                        style: const TextStyle(
                          color: AppColors.textDim,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ] else if (email.isNotEmpty) ...[
                      const Icon(Icons.mail_outline,
                          size: 12, color: AppColors.textDim),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textDim,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Badge de confirmación
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.cyan.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.cyan.withOpacity(0.4)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle, size: 12, color: AppColors.cyan),
                    SizedBox(width: 4),
                    Text(
                      'Asistirá',
                      style: TextStyle(
                        color: AppColors.cyan,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              if (dateStr.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  dateStr,
                  style: const TextStyle(
                    color: AppColors.textDim,
                    fontSize: 10,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
