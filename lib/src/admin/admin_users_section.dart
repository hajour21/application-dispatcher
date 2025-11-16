import 'package:flutter/material.dart';
import '../../models/user.dart';
import '../../models/city.dart';
import 'admin_helpers.dart';
import '../services/firestore_service.dart';
import '../../models/work_history.dart';

final FirestoreService _svc = FirestoreService();

Future<UserWorkHistory> _fetchHistory(String userId) => _svc.getUserWorkHistory(userId);
Future<String?> _fetchDeltaText(String userId) => _svc.getLastAssignmentDeltaText(userId);

// Désactive tous les logs console de diagnostic pour ce widget.
// Passe à true si tu veux réactiver temporairement.
const bool _debugConsole = false;
void _dlog(Object? msg) {
  if (_debugConsole) {
    // ignore: avoid_print
    print(msg);
  }
}

class AdminUsersSection extends StatelessWidget {
  final List<User> users;
  final List<City> cities;
  final Future<void> Function(String userId, String? cityId) onAssign;
  final VoidCallback? onShowHistory;

  const AdminUsersSection({
    super.key,
    required this.users,
    required this.cities,
    required this.onAssign,
    this.onShowHistory,
  });

  @override
  Widget build(BuildContext context) {
    final unassigned = users.where((u) => (u.cityId ?? '').isEmpty).toList();
    final assigned = users.where((u) => (u.cityId ?? '').isNotEmpty).toList();
    final display = [...unassigned, ...assigned];

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenHeight = MediaQuery.of(context).size.height;
        final isSmallScreen = constraints.maxWidth < 600;
        final isVerySmallHeight = screenHeight < 700;

        return Container(
          margin: EdgeInsets.symmetric(
            horizontal: isSmallScreen ? 12 : 16,
            vertical: isSmallScreen ? 6 : 8,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(context, isSmallScreen),
              _buildUsersList(context, display, isSmallScreen, isVerySmallHeight),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, bool isSmallScreen) {
    return Container(
      padding: EdgeInsets.all(isSmallScreen ? 10 : 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A237E), Color(0xFF0D47A1)],
        ),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(isSmallScreen ? 6 : 7),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.people_rounded, color: Colors.white, size: 18),
          ),
          SizedBox(width: isSmallScreen ? 8 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Utilisateurs',
                  style: TextStyle(
                    fontSize: isSmallScreen ? 13 : 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
                if (!isSmallScreen)
                  Text(
                    'Glissez vers les villes',
                    style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.9)),
                  ),
              ],
            ),
          ),
          if (onShowHistory != null)
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onShowHistory,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isSmallScreen ? 7 : 10,
                    vertical: isSmallScreen ? 5 : 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.history_rounded, color: Colors.white, size: 17),
                      if (!isSmallScreen) ...[
                        const SizedBox(width: 5),
                        const Text('Historique',
                            style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildUsersList(
      BuildContext context,
      List<User> display,
      bool isSmallScreen,
      bool isVerySmallHeight,
      ) {
    final double listHeight = isVerySmallHeight ? 140 : (isSmallScreen ? 155 : 170);

    return Container(
      height: listHeight,
      padding: EdgeInsets.symmetric(vertical: isSmallScreen ? 10 : 12),
      child: display.isEmpty
          ? Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_off_rounded, size: isSmallScreen ? 36 : 42, color: Colors.grey.shade300),
            SizedBox(height: isSmallScreen ? 6 : 8),
            Text('Aucun utilisateur',
                style: TextStyle(fontSize: isSmallScreen ? 11 : 13, color: Colors.grey.shade600)),
          ],
        ),
      )
          : ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: isSmallScreen ? 10 : 14),
        itemCount: display.length,
        separatorBuilder: (_, __) => SizedBox(width: isSmallScreen ? 8 : 10),
        itemBuilder: (context, index) {
          final u = display[index];
          final isAssigned = (u.cityId ?? '').isNotEmpty;

          // cityName sûr
          final cityName = getCityNameHelper(u.cityId, cities).isNotEmpty
              ? getCityNameHelper(u.cityId, cities)
              : '—';

          return LongPressDraggable<User>(
            data: u,
            feedback: _buildFeedback(u, isSmallScreen),
            childWhenDragging: Opacity(
              opacity: 0.3,
              child: _buildUserCard(context, u, isAssigned, cityName, isSmallScreen, isVerySmallHeight),
            ),
            child: _buildUserCard(context, u, isAssigned, cityName, isSmallScreen, isVerySmallHeight),
          );
        },
      ),
    );
  }

  Widget _buildFeedback(User u, bool isSmallScreen) {
    return Material(
      elevation: 12,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: isSmallScreen ? 120 : 140,
        height: isSmallScreen ? 75 : 85,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1A237E), Color(0xFF0D47A1)],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1A237E).withOpacity(0.4),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.drag_indicator_rounded, color: Colors.white, size: 28),
            SizedBox(height: isSmallScreen ? 4 : 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                u.name,
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildUserCard(
      BuildContext context,
      User u,
      bool isAssigned,
      String cityName,
      bool isSmallScreen,
      bool isVerySmallHeight,
      ) {
    final cardWidth = isSmallScreen ? 120.0 : 135.0;
    final avatarSize = isSmallScreen ? 40.0 : (isVerySmallHeight ? 42.0 : 44.0);
    final notAssignedLabel = isAssigned ? cityName : 'Non affecté';

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => _onUserTap(context, u),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: cardWidth,
          height: isVerySmallHeight ? 130 : 145,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isAssigned ? Colors.green.shade200 : Colors.orange.shade200,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: (isAssigned ? Colors.green : Colors.orange).withOpacity(0.12),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12.5),
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: isVerySmallHeight ? 6 : 8),
                  Container(
                    width: avatarSize,
                    height: avatarSize,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isAssigned
                            ? [Colors.green.shade400, Colors.green.shade600]
                            : [Colors.orange.shade400, Colors.orange.shade600],
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (isAssigned ? Colors.green : Colors.orange).withOpacity(0.25),
                          blurRadius: 6,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      u.name.isNotEmpty ? u.name[0].toUpperCase() : '?',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isSmallScreen ? 16 : 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  SizedBox(height: isVerySmallHeight ? 4 : 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      u.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: isSmallScreen ? 11 : 12,
                        color: const Color(0xFF1A237E),
                      ),
                    ),
                  ),
                  SizedBox(height: isVerySmallHeight ? 2 : 3),
                  if (!isVerySmallHeight)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.email_outlined, size: 8, color: Colors.grey.shade500),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text(
                              u.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: isSmallScreen ? 8 : 9, color: Colors.grey.shade600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  SizedBox(height: isVerySmallHeight ? 4 : 5),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    padding: EdgeInsets.symmetric(
                      horizontal: isSmallScreen ? 4 : 6,
                      vertical: isSmallScreen ? 3 : 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isAssigned
                            ? [Colors.green.shade50, Colors.green.shade100]
                            : [Colors.orange.shade50, Colors.orange.shade100],
                      ),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isAssigned ? Colors.green.shade300 : Colors.orange.shade300,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isAssigned ? Icons.location_city_rounded : Icons.location_off_rounded,
                          size: isSmallScreen ? 9 : 10,
                          color: isAssigned ? Colors.green.shade700 : Colors.orange.shade700,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            notAssignedLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: isSmallScreen ? 8 : 9,
                              color: isAssigned ? Colors.green.shade800 : Colors.orange.shade800,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildAssignmentDelta(u),
                  SizedBox(height: isVerySmallHeight ? 5 : 6),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onUserTap(BuildContext context, User u) async {
    try {
      // Loader
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 16),
              Text('Chargement des données Firebase...'),
            ],
          ),
        ),
      );

      final history = await _fetchHistory(u.id);

      // (Optionnel) — logs silencieux (désactivés par défaut)
      if (_debugConsole) {
        _dlog('\n=== 🔍 DIAGNOSTIC DÉTAILLÉ User: ${u.name} (${u.id}) ===');
        _dlog('📊 Total heures: ${history.totalHours}');
        _dlog('📅 Jours enregistrés: ${history.daily.length}');
        _dlog('✅ Jours avec heures > 0: ${history.daily.values.where((h) => h > 0).length}');
        _dlog('🏙️  Affectations: ${history.assignments.length}');
        _dlog('⏱️  Intervalles: ${history.gaps.length}');
        if (history.daily.isNotEmpty) {
          final sorted = history.daily.entries.toList()..sort((a, b) => b.key.compareTo(a.key));
          final maxCount = sorted.length < 5 ? sorted.length : 5;
          _dlog('\n📋 5 derniers jours (réels):');
          for (int i = 0; i < maxCount; i++) {
            _dlog('   ${sorted[i].key}: ${sorted[i].value}h');
          }
        }
        if (history.gaps.isNotEmpty) {
          for (final g in history.gaps) {
            _dlog('   GAP ${g.fromCity} → ${g.toCity}: ${g.hours}h  (${g.fromDate} → ${g.toDate})');
          }
        }
        _dlog('=== FIN DIAGNOSTIC ===\n');
      }

      // Fermer le loader
      if (Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      // DIALOG DETAILS
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              const Icon(Icons.history_rounded, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text('Historique – ${u.name}', overflow: TextOverflow.ellipsis)),
            ],
          ),
          content: SizedBox(
            width: 450,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (history.gaps.isNotEmpty) ...[
                    _buildSectionHeader('Intervalles (${history.gaps.length})'),
                    _buildRealGaps(history.gaps),
                  ],
                  if (history.gaps.isEmpty)
                    _buildNoRealData(),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildRealGaps(List<AssignmentGap> gaps) {
    return Column(
      children: gaps.map((gap) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.orange.shade200),
        ),
        child: Row(
          children: [
            Icon(Icons.swap_horiz, size: 24, color: Colors.orange.shade600),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${gap.fromCity} → ${gap.toCity}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  Text(
                    '${_formatDateDisplay(gap.fromDate.toIso8601String())} - ${_formatDateDisplay(gap.toDate.toIso8601String())}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            Text('${gap.hours.toStringAsFixed(1)}h',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.orange.shade800)),
          ],
        ),
      )).toList(),
    );
  }

  Widget _buildNoRealData() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(8)),
      child: Column(
        children: [
          Icon(Icons.info_outline, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text('Aucune donnée historique',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
          const SizedBox(height: 8),
          Text('Vérifiez les collections Firebase: workdays et user_city_history',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1A237E))),
    );
  }

  String _formatDateDisplay(String dateStr) {
    final date = DateTime.tryParse(dateStr);
    if (date == null) return dateStr;
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Widget _buildAssignmentDelta(User u) {
    return FutureBuilder<String?>(
      future: _fetchDeltaText(u.id),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 6),
            child: SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Δ erreur',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, color: Colors.red[700], fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
          );
        }
        final text = snap.data;
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            text ?? 'Δ affectations: —',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: Colors.grey[800], fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
        );
      },
    );
  }
}