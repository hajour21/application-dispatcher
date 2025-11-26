import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../models/work_history.dart';
import '../../services/firestore_service.dart';

final FirestoreService _svc = FirestoreService();
Future<UserWorkHistory> _fetchHistory(String userId) =>
    _svc.getUserWorkHistory(userId);

class UserHistoryList extends StatefulWidget {
  final String userId;
  final String userName;

  const UserHistoryList({super.key, required this.userId, required this.userName});

  @override
  State<UserHistoryList> createState() => _UserHistoryListState();
}

class _UserHistoryListState extends State<UserHistoryList> {
  DateTime? _selectedDay;
  late Future<UserWorkHistory> _historyFuture;

  @override
  void initState() {
    super.initState();
    _historyFuture = _fetchHistory(widget.userId);
  }

  @override
  void didUpdateWidget(covariant UserHistoryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _historyFuture = _fetchHistory(widget.userId);
    }
  }

  // === FONCTIONS HELPER ===
  String ymdKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String formatDay(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Widget dayHeader(String label, {double? totalHours}) => Container(
    margin: const EdgeInsets.only(top: 12, bottom: 8, left: 12, right: 12),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [
          const Color(0xFF1A237E).withOpacity(0.08),
          const Color(0xFF0D47A1).withOpacity(0.08),
        ],
      ),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.calendar_today,
          size: 14,
          color: Color(0xFF1A237E),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1A237E),
              letterSpacing: 0.3,
            ),
          ),
        ),

        // 👇 Badge "Total X.Xh" à droite
        if (totalHours != null && totalHours > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.08),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Colors.green.withOpacity(0.4),
                width: 0.8,
              ),
            ),
            child: Text(
              'Total : ${totalHours.toStringAsFixed(1)}h',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.green,
              ),
            ),
          ),
      ],
    ),
  );

  Widget errorBox(String title, String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.error_outline,
              size: 48,
              color: Colors.red,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: Colors.red,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[700],
            ),
          ),
        ],
      ),
    ),
  );

  Widget emptyBox(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.history_toggle_off,
              size: 48,
              color: Colors.grey[400],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    ),
  );

  // Normalisation des timestamps
  Timestamp? _normalizeTs(dynamic raw) {
    try {
      if (raw is Timestamp) return raw;
      if (raw is DateTime) return Timestamp.fromDate(raw);
      if (raw is int) return Timestamp.fromDate(DateTime.fromMillisecondsSinceEpoch(raw));
      if (raw is String) return Timestamp.fromDate(DateTime.parse(raw));
    } catch (_) {}
    return null;
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay ?? now,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 3),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF1A237E),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF1A237E),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) setState(() => _selectedDay = picked);
  }

  void _clearDay() => setState(() => _selectedDay = null);

  Widget _historyTile(Map<String, dynamic> e) {
    final action = e['action'] ?? 'assigned';
    final cityName = e['newCityName'] ?? '—';
    final prev = e['previousCityName'] ?? 'Aucune';
    final by = e['changedBy'] ?? '—';
    final when = (e['_ts'] as Timestamp).toDate();
    final isNew = action == 'assigned' && (prev == 'Aucune' || prev == '' || prev == null);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isNew
                      ? [
                    Colors.green.withOpacity(0.15),
                    Colors.green.withOpacity(0.1),
                  ]
                      : [
                    Colors.blue.withOpacity(0.15),
                    Colors.blue.withOpacity(0.1),
                  ],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isNew ? Icons.person_add : Icons.swap_horiz,
                color: isNew ? Colors.green : Colors.blue,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isNew ? 'Nouvelle affectation' : 'Changement de ville',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: isNew ? Colors.green : Colors.blue,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A237E).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isNew ? 'Ville : $cityName' : 'De $prev → $cityName',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF1A237E),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.person_outline, size: 14, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        'Par : $by',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.access_time, size: 14, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        'Le ${_format(when)}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _format(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} ${d.hour}h${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final query = FirebaseFirestore.instance
        .collection('user_city_history')
        .where('userId', isEqualTo: widget.userId)
        .limit(400);

    return Column(
      children: [
        // Header stylisé
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF1A237E).withOpacity(0.05),
                const Color(0xFF0D47A1).withOpacity(0.05),
              ],
            ),
            border: Border(
              bottom: BorderSide(color: Colors.grey.shade200),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF1A237E), Color(0xFF0D47A1)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1A237E).withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.history,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Historique de ${widget.userName}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Color(0xFF1A237E),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _selectedDay == null
                              ? 'Toutes les affectations de ville'
                              : 'Jour : ${formatDay(_selectedDay!)}',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ElevatedButton.icon(
                    onPressed: _pickDay,
                    icon: const Icon(Icons.event, size: 18),
                    label: const Text('Calendrier'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1A237E),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  if (_selectedDay != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Effacer le filtre',
                      onPressed: _clearDay,
                      icon: const Icon(Icons.clear, color: Color(0xFF1A237E)),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.red.shade50,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),

        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: query.snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1A237E)),
                  ),
                );
              }
              if (snapshot.hasError) {
                return errorBox('Erreur', snapshot.error.toString());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return emptyBox(_selectedDay == null
                    ? 'Aucun événement pour cet utilisateur.'
                    : 'Aucun événement ce jour-là.');
              }

              // Normalisation date + filtrage mémoire
              final events = <Map<String, dynamic>>[];
              for (final d in snapshot.data!.docs) {
                final m = d.data();

                final ts = _normalizeTs(m['timestamp']);
                if (ts == null) continue;

                if (_selectedDay != null) {
                  final eventDate = ts.toDate();
                  final same = eventDate.year == _selectedDay!.year &&
                      eventDate.month == _selectedDay!.month &&
                      eventDate.day == _selectedDay!.day;
                  if (!same) continue;
                }

                events.add({...m, '_ts': ts});
              }

              if (events.isEmpty) {
                return emptyBox(_selectedDay == null
                    ? 'Aucun événement valide à afficher'
                    : 'Aucun événement ce jour-là.');
              }

              // Groupage par jour
              final Map<String, List<Map<String, dynamic>>> byDay = {};
              for (final e in events) {
                final dt = (e['_ts'] as Timestamp).toDate();
                final key = ymdKey(dt);
                (byDay[key] ??= []).add(e);
              }

              final dayKeys = byDay.keys.toList()..sort((a, b) => b.compareTo(a));

              return FutureBuilder<UserWorkHistory>(
                future: _historyFuture,
                builder: (context, histSnap) {
                  final daily = histSnap.data?.daily ?? const <String, double>{};

                  return ListView.builder(
                    padding: const EdgeInsets.only(bottom: 12, left: 12, right: 12),
                    itemCount: dayKeys.length,
                    itemBuilder: (_, idx) {
                      final key = dayKeys[idx];
                      final parts = key.split('-');
                      final label = formatDay(DateTime(
                        int.parse(parts[0]),
                        int.parse(parts[1]),
                        int.parse(parts[2]),
                      ));

                      // 👇 Récup total d'heures pour ce jour (YYYY-MM-DD)
                      final double dayHours = (daily[key] ?? 0.0);

                      final items = byDay[key]!
                        ..sort((a, b) {
                          final ta = (a['_ts'] as Timestamp).toDate();
                          final tb = (b['_ts'] as Timestamp).toDate();
                          return tb.compareTo(ta);
                        });

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 👇 entête avec "Total : X.Xh"
                          dayHeader(
                            label,
                            totalHours: dayHours > 0 ? dayHours : null,
                          ),
                          ...items.map((e) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _historyTile(e),
                          )),
                        ],
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}