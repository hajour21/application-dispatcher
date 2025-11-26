
import 'package:flutter/material.dart';
import '../../services/firestore_service.dart';

class CityUsersSheet extends StatefulWidget {
  final String? cityId;
  final String? cityName;

  const CityUsersSheet({
    super.key,
    this.cityId,
    this.cityName,
  });

  @override
  State<CityUsersSheet> createState() => _CityUsersSheetState();
}

class _CityUsersSheetState extends State<CityUsersSheet> {
  DateTime? _selectedDay;
  final FirestoreService _service = FirestoreService();

  bool get _isGlobalView => widget.cityId == null || widget.cityId!.isEmpty;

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

  String _formatDay(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header avec titre
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF1A237E),
                const Color(0xFF0D47A1),
              ],
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.location_city,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isGlobalView ? 'Toutes les villes' : widget.cityName ?? 'Ville',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Historique des affectations',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withOpacity(0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Barre calendrier
        Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(12),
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
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF1A237E).withOpacity(0.1),
                      const Color(0xFF0D47A1).withOpacity(0.1),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.calendar_month, size: 20, color: Color(0xFF1A237E)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _selectedDay == null
                      ? 'Tous les jours'
                      : _formatDay(_selectedDay!),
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
                label: const Text('Filtrer'),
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
                InkWell(
                  onTap: _clearDay,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.clear, color: Colors.red, size: 20),
                  ),
                ),
              ],
            ],
          ),
        ),

        // Liste des jours → villes → utilisateurs
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: _service.getGlobalCityHistory(day: _selectedDay),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1A237E)),
                  ),
                );
              }

              if (!snap.hasData || snap.data!.isEmpty) {
                return _emptyBox(
                  _selectedDay == null
                      ? 'Aucune affectation trouvée'
                      : 'Aucune affectation pour ce jour',
                );
              }

              // Groupage par jour puis par ville
              final Map<String, List<Map<String, dynamic>>> dayCityUsers = {};
              for (var e in snap.data!) {
                final date = (e['timestamp'] as dynamic).toDate();
                final dateKey = _formatDay(date);
                dayCityUsers[dateKey] ??= [];
                dayCityUsers[dateKey]!.add(e);
              }

              // Trier les dates inversées : aujourd’hui en premier
              final dayKeys = dayCityUsers.keys.toList()
                ..sort((a, b) {
                  final daParts = a.split('/').map(int.parse).toList();
                  final dbParts = b.split('/').map(int.parse).toList();
                  final da = DateTime(daParts[2], daParts[1], daParts[0]);
                  final db = DateTime(dbParts[2], dbParts[1], dbParts[0]);
                  return db.compareTo(da); // inversé
                });

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: dayKeys.length,
                itemBuilder: (_, idx) {
                  final dayKey = dayKeys[idx];
                  final users = dayCityUsers[dayKey]!;

                  // Groupage par ville pour ce jour
                  final Map<String, List<Map<String, dynamic>>> cityUsers = {};
                  for (var u in users) {
                    final city = u['newCityName'] ?? 'Aucune ville';
                    cityUsers[city] ??= [];
                    cityUsers[city]!.add(u);
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dayKey,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A237E),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...cityUsers.entries.map((entry) {
                        final city = entry.key;
                        final usersList = entry.value;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              city,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0D47A1),
                              ),
                            ),
                            ...usersList.map((u) => _userCard(u)).toList(),
                            const SizedBox(height: 12),
                          ],
                        );
                      }).toList(),
                      const SizedBox(height: 16),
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

  Widget _userCard(Map<String, dynamic> u) {
    final userName = u['userName'] ?? 'Utilisateur';
    final changedBy = u['changedBy'] ?? '—';

    return Container(
      padding: const EdgeInsets.all(10),
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF1A237E).withOpacity(0.8),
                  const Color(0xFF0D47A1).withOpacity(0.8),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                userName.isNotEmpty ? userName[0].toUpperCase() : '?',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: Color(0xFF1A237E),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.person_outline, size: 12, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Modifié par : $changedBy',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyBox(String msg) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF1A237E).withOpacity(0.05),
                const Color(0xFF0D47A1).withOpacity(0.05),
              ],
            ),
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
            fontWeight: FontWeight.w500,
            color: Colors.grey[600],
          ),
        ),
      ],
    ),
  );
}