import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class GlobalCityHistoryList extends StatefulWidget {
  const GlobalCityHistoryList({super.key});

  @override
  State<GlobalCityHistoryList> createState() => _GlobalCityHistoryListState();
}

class _GlobalCityHistoryListState extends State<GlobalCityHistoryList> {
  DateTime? _selectedDay;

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

  String _ymdKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _formatDay(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  String _formatFull(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} ${d.hour}h${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
        .collection('user_city_history')
        .orderBy('timestamp', descending: true)
        .limit(400)
        .snapshots();

    return Column(
      children: [
        // Barre calendrier stylisée
        Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF1A237E).withOpacity(0.05),
                const Color(0xFF0D47A1).withOpacity(0.05),
              ],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFF1A237E).withOpacity(0.1),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A237E).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.calendar_month,
                  size: 20,
                  color: Color(0xFF1A237E),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _selectedDay == null
                      ? 'Historique global (tous les jours)'
                      : 'Historique du ${_formatDay(_selectedDay!)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A237E),
                    fontSize: 14,
                  ),
                ),
              ),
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
        ),

        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1A237E)),
                  ),
                );
              }
              if (snap.hasError) {
                return _errorBox('Erreur Firestore', snap.error.toString());
              }
              if (!snap.hasData || snap.data!.docs.isEmpty) {
                return _emptyBox('Aucun document dans user_city_history.');
              }

              final events = <Map<String, dynamic>>[];
              for (final doc in snap.data!.docs) {
                final m = doc.data();
                if (m['timestamp'] is! Timestamp) continue;
                final ts = m['timestamp'] as Timestamp;

                if (_selectedDay != null) {
                  final d = ts.toDate();
                  final same = d.year == _selectedDay!.year &&
                      d.month == _selectedDay!.month &&
                      d.day == _selectedDay!.day;
                  if (!same) continue;
                }

                events.add({...m, '_ts': ts});
              }

              if (events.isEmpty) {
                return _emptyBox(_selectedDay == null
                    ? 'Aucun événement valide à afficher.'
                    : 'Aucun événement pour ce jour.');
              }

              // Groupage par jour
              final Map<String, List<Map<String, dynamic>>> byDay = {};
              for (final e in events) {
                final dt = (e['_ts'] as Timestamp).toDate();
                (byDay[_ymdKey(dt)] ??= []).add(e);
              }
              final dayKeys = byDay.keys.toList()..sort((a, b) => b.compareTo(a));

              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 12, left: 12, right: 12),
                itemCount: dayKeys.length,
                itemBuilder: (_, idx) {
                  final key = dayKeys[idx];
                  final parts = key.split('-');
                  final label = _formatDay(DateTime(
                    int.parse(parts[0]),
                    int.parse(parts[1]),
                    int.parse(parts[2]),
                  ));
                  final items = byDay[key]!
                    ..sort((a, b) {
                      final ta = (a['_ts'] as Timestamp).toDate();
                      final tb = (b['_ts'] as Timestamp).toDate();
                      return tb.compareTo(ta);
                    });

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _dayHeader(label),
                      ...items.map((e) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _tile(e),
                      )),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _tile(Map<String, dynamic> e) {
    final userName = e['userName'] ?? 'Utilisateur';
    final newCityName = e['newCityName'] ?? '—';
    final changedBy = e['changedBy'] ?? '—';
    final desc = e['actionDescription'] ?? '';
    final when = (e['_ts'] as Timestamp).toDate();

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
                  colors: [
                    const Color(0xFF1A237E).withOpacity(0.1),
                    const Color(0xFF0D47A1).withOpacity(0.1),
                  ],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.location_city,
                color: Color(0xFF1A237E),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          userName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: Color(0xFF1A237E),
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: Colors.grey,
                      ),
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A237E).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          newCityName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: Color(0xFF1A237E),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (desc.toString().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      desc.toString(),
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[700],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.person_outline, size: 14, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        'Par : $changedBy',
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
                        'Le ${_formatFull(when)}',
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

  Widget _dayHeader(String label) => Container(
    margin: const EdgeInsets.only(top: 12, bottom: 8),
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
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1A237E),
            letterSpacing: 0.3,
          ),
        ),
      ],
    ),
  );

  Widget _emptyBox(String msg) => Center(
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
          msg,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
      ],
    ),
  );

  Widget _errorBox(String title, String msg) => Center(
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
            msg,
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
}