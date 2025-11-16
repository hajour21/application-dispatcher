import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../bottom_sheets/city_users_sheet.dart';
import '../bottom_sheets/user_history_list.dart';
import '../shared/ui_helpers.dart';

class AllUsersList extends StatefulWidget {
  const AllUsersList({super.key});
  @override
  State<AllUsersList> createState() => _AllUsersListState();
}

class _AllUsersListState extends State<AllUsersList> {
  final Map<String, String> _citiesCache = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _subscribeCities();
  }

  void _subscribeCities() {
    FirebaseFirestore.instance
        .collection('cities')
        .orderBy('name')
        .snapshots()
        .listen((snap) {
      final map = <String, String>{};
      for (final doc in snap.docs) {
        final data = doc.data();
        map[doc.id] = (data['name'] ?? 'Inconnue') as String;
      }
      if (mounted) {
        setState(() {
          _citiesCache
            ..clear()
            ..addAll(map);
        });
      }
    }, onError: (e) => debugPrint('❌ Erreur chargement cities: $e'));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = FirebaseFirestore.instance
        .collection('users')
        .orderBy('name');

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchController,
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: 'Rechercher par nom ou email…',
              hintStyle: TextStyle(color: Colors.grey[400]),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF1A237E)),
              filled: true,
              fillColor: const Color(0xFFF5F5F5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF1A237E), width: 2),
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                icon: const Icon(Icons.clear, color: Colors.grey),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
                  : null,
            ),
            onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
          ),
        ),
        Divider(height: 1, color: Colors.grey.shade200),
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
                final error = snapshot.error.toString();
                if (error.contains('permission-denied')) {
                  return errorBox('Permission refusée',
                      'Le rôle manager doit avoir READ sur la collection "users".');
                }
                return errorBox('Erreur de chargement', error);
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return emptyBox('Aucun utilisateur trouvé');
              }

              // Exclure ADMIN côté UI
              final all = snapshot.data!.docs.where((d) {
                final role = (d.data()['role'] ?? '').toString();
                return role != AuthService.roleAdmin;
              }).toList();

              // Filtre de recherche (nom/email)
              final users = _searchQuery.isEmpty
                  ? all
                  : all.where((d) {
                final data = d.data();
                final name = (data['name'] ?? '').toString().toLowerCase();
                final email = (data['email'] ?? '').toString().toLowerCase();
                return name.contains(_searchQuery) || email.contains(_searchQuery);
              }).toList();

              if (users.isEmpty) return emptyBox('Aucun résultat pour cette recherche');

              return ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: users.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final doc = users[i];
                  final data = doc.data();
                  return _userTile(
                    context: context,
                    userId: doc.id,
                    name: (data['name'] ?? 'Sans nom') as String,
                    email: (data['email'] ?? '') as String,
                    cityId: (data['cityId'] ?? '') as String,
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _userTile({
    required BuildContext context,
    required String userId,
    required String name,
    required String email,
    required String cityId,
  }) {
    final cityName = cityId.isEmpty ? 'Aucune ville' : (_citiesCache[cityId] ?? 'Chargement…');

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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => openSheet(context, UserHistoryList(userId: userId, userName: name)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        const Color(0xFF1A237E).withOpacity(0.8),
                        const Color(0xFF0D47A1).withOpacity(0.8),
                      ],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1A237E).withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: const TextStyle(
                        fontSize: 20,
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
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          color: Color(0xFF1A237E),
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.email_outlined, size: 14, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              email,
                              style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.location_city, size: 14, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Text(
                            'Ville : $cityName',
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    if (cityId.isNotEmpty) {
                      final resolved = (cityName == 'Chargement…' && _citiesCache.containsKey(cityId))
                          ? _citiesCache[cityId]!
                          : cityName;
                      openSheet(context, CityUsersSheet(cityId: cityId, cityName: resolved));
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _cityColor(cityName),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _cityBorderColor(cityName),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      cityName.length > 12 ? '${cityName.substring(0, 12)}…' : cityName,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _cityTextColor(cityName),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color? _cityColor(String cityName) {
    if (cityName == 'Aucune ville') return Colors.grey[200];
    if (cityName == 'Chargement…') return Colors.amber[100];
    final palette = [
      Colors.blue[50],
      Colors.green[50],
      Colors.orange[50],
      Colors.purple[50],
      Colors.red[50],
      Colors.teal[50],
    ];
    final i = cityName.hashCode % palette.length;
    return palette[i];
  }

  Color _cityBorderColor(String cityName) {
    if (cityName == 'Aucune ville') return Colors.grey.shade400;
    if (cityName == 'Chargement…') return Colors.amber.shade300;
    final palette = [
      Colors.blue.shade200,
      Colors.green.shade200,
      Colors.orange.shade200,
      Colors.purple.shade200,
      Colors.red.shade200,
      Colors.teal.shade200,
    ];
    final i = cityName.hashCode % palette.length;
    return palette[i];
  }

  Color _cityTextColor(String cityName) {
    if (cityName == 'Aucune ville') return Colors.grey.shade700;
    if (cityName == 'Chargement…') return Colors.amber.shade800;
    final palette = [
      Colors.blue.shade700,
      Colors.green.shade700,
      Colors.orange.shade700,
      Colors.purple.shade700,
      Colors.red.shade700,
      Colors.teal.shade700,
    ];
    final i = cityName.hashCode % palette.length;
    return palette[i];
  }
}