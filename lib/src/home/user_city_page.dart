// lib/src/home/user_city_page.dart
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fa;

import '../services/auth_service.dart';

class UserCityPage extends StatefulWidget {
  const UserCityPage({super.key});

  @override
  State<UserCityPage> createState() => _UserCityPageState();
}

class _UserCityPageState extends State<UserCityPage> {
  final _auth = fa.FirebaseAuth.instance;
  final AuthService _authService = AuthService();

  // Cache cityId -> cityName
  final Map<String, String> _cityNameCache = {};

  Future<String> _getCityName(String? cityId) async {
    if (cityId == null || cityId.isEmpty) return 'Non affecté';
    final cached = _cityNameCache[cityId];
    if (cached != null) return cached;
    final name = await _authService.getCityNameById(cityId) ?? 'Ville inconnue';
    _cityNameCache[cityId] = name;
    return name;
  }

  Future<String> _resolveCityName({String? id, String? nameFromDoc}) async {
    if (nameFromDoc != null && nameFromDoc.trim().isNotEmpty) {
      return nameFromDoc.trim();
    }
    final name = await _getCityName(id);
    if ((name == 'Ville inconnue' || name == 'Non affecté') &&
        id != null &&
        id.isNotEmpty) {
      return '($id)'; // fallback debug
    }
    return name;
  }

  @override
  Widget build(BuildContext context) {
    final current = _auth.currentUser;
    if (current == null) {
      return const Scaffold(
        body: Center(child: Text('Veuillez vous connecter.')),
      );
    }

    final uid = current.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ma ville & Historique'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _authService.getCurrentUserData(),
        builder: (context, userSnap) {
          if (userSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (userSnap.hasError) {
            return Center(child: Text('Erreur: ${userSnap.error}'));
          }

          final userData = userSnap.data;
          if (userData == null) {
            return const Center(child: Text('Utilisateur introuvable.'));
          }

          final userName = (userData['name'] as String?) ?? 'Utilisateur';
          final userEmail = (userData['email'] as String?) ?? '';
          final userCityId = userData['cityId'] as String?;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bandeau utilisateur
              _HeaderUserBand(
                userName: userName,
                userEmail: userEmail,
                futureCityName: _getCityName(userCityId),
                assigned: userCityId != null && userCityId.isNotEmpty,
              ),

              // Carte "Ma ville"
              if (userCityId != null && userCityId.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    '🏙️ Ma ville actuelle',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FutureBuilder<String>(
                    future: _getCityName(userCityId),
                    builder: (context, snapshot) {
                      final currentCity = snapshot.data ?? 'Chargement...';
                      return Card(
                        elevation: 3,
                        child: Container(
                          height: 150,
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.location_city, size: 48, color: Colors.blue),
                              const SizedBox(height: 12),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child: Text(
                                  currentCity,
                                  key: ValueKey(currentCity),
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Vous êtes affecté à cette ville',
                                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],

              // Titre Historique
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  '📊 Historique des affectations',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),

              // Liste Historique
              Expanded(
                child: StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _authService.streamUserCityHistory(uid),
                  builder: (context, histSnap) {
                    if (histSnap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (histSnap.hasError) {
                      return Center(child: Text('Erreur historique: ${histSnap.error}'));
                    }

                    final history = histSnap.data ?? [];
                    if (history.isEmpty) {
                      return _EmptyState(
                        icon: Icons.history,
                        title: 'Aucun mouvement',
                        subtitle: 'Vous n\'avez pas encore d\'historique d\'affectation.',
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: history.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final h = history[index];

                        // Helpers locaux
                        String? pickString(List<String> keys) {
                          for (final k in keys) {
                            final v = h[k];
                            if (v is String && v.trim().isNotEmpty) return v.trim();
                          }
                          return null;
                        }

                        Timestamp? pickTs(List<String> keys) {
                          for (final k in keys) {
                            final v = h[k];
                            if (v is Timestamp) return v;
                          }
                          return null;
                        }

                        final previousCityId = pickString(['oldCityId', 'previousCityId']);
                        final currentCityId  = pickString(['newCityId', 'cityId']);
                        final prevNameDoc    = pickString(['oldCityName', 'previousCityName']);
                        final currNameDoc    = pickString(['newCityName', 'cityName']);
                        final assignedBy     = pickString(['changedBy', 'assignedBy']) ?? 'Système';
                        final timestamp      = pickTs(['at', 'timestamp'])?.toDate();

                        final type = (h['type'] as String?) ??
                            ((previousCityId == null || previousCityId.isEmpty)
                                ? 'new_assignment'
                                : 'city_change');

                        // Résolution asynchrone, mais compactée pour éviter 2 FutureBuilder imbriqués
                        return FutureBuilder<List<String>>(
                          future: () async {
                            final prev = await _resolveCityName(
                              id: previousCityId,
                              nameFromDoc: prevNameDoc,
                            );
                            final curr = await _resolveCityName(
                              id: currentCityId,
                              nameFromDoc: currNameDoc,
                            );
                            return [prev, curr];
                          }(),
                          builder: (context, nameSnap) {
                            if (nameSnap.connectionState == ConnectionState.waiting) {
                              return const Card(
                                elevation: 2,
                                child: ListTile(
                                  leading: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                  title: Text('Chargement...'),
                                ),
                              );
                            }

                            final prevName = nameSnap.data?[0] ?? 'Non affecté';
                            final currName = nameSnap.data?[1] ?? 'Ville inconnue';

                            final isInitial = type == 'new_assignment' ||
                                previousCityId == null ||
                                previousCityId.isEmpty;

                            final titleText = isInitial
                                ? 'Affectation initiale → $currName'
                                : '$prevName → $currName';

                            return Card(
                              elevation: 2,
                              child: ListTile(
                                leading: Icon(
                                  isInitial ? Icons.add_circle : Icons.swap_horiz,
                                  color: isInitial ? Colors.green : Colors.blue,
                                ),
                                title: Text(
                                  titleText,
                                  style: const TextStyle(fontWeight: FontWeight.w500),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (timestamp != null)
                                      Text(
                                        'Le ${_fmt(timestamp)}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    Text(
                                      'Par: $assignedBy',
                                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                                    ),
                                  ],
                                ),
                                trailing: isInitial
                                    ? const Icon(Icons.new_releases, color: Colors.green)
                                    : const Icon(Icons.change_circle, color: Colors.blue),
                              ),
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
        },
      ),
    );
  }

  String _fmt(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }
}

class _HeaderUserBand extends StatelessWidget {
  final String userName;
  final String userEmail;
  final Future<String> futureCityName;
  final bool assigned;

  const _HeaderUserBand({
    required this.userName,
    required this.userEmail,
    required this.futureCityName,
    required this.assigned,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: Colors.blue[50],
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Colors.blue,
            child: Text(
              userName.isNotEmpty ? userName[0].toUpperCase() : '?',
              style: const TextStyle(color: Colors.white),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(userName,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text(userEmail, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 8),
                FutureBuilder<String>(
                  future: futureCityName,
                  builder: (context, snapshot) {
                    final currentCity = snapshot.data ?? 'Chargement...';
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: assigned ? Colors.green[100] : Colors.orange[100],
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            assigned ? Icons.location_on : Icons.location_off,
                            size: 16,
                            color: assigned ? Colors.green[800] : Colors.orange[800],
                          ),
                          const SizedBox(width: 6),
                          Text(
                            assigned ? 'Ville actuelle : $currentCity' : 'Non affecté',
                            style: TextStyle(
                              color: assigned ? Colors.green[800] : Colors.orange[800],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final grey = Colors.grey[400];
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 60, color: grey),
            const SizedBox(height: 16),
            Text(title,
                style:
                const TextStyle(fontSize: 18, color: Colors.grey, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
