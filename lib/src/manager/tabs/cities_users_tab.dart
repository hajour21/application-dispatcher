import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../models/user.dart';
import '../../services/auth_service.dart';
import '../shared/ui_helpers.dart';

class CitiesUsersTab extends StatelessWidget {
  const CitiesUsersTab({super.key});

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

  @override
  Widget build(BuildContext context) {
    final citiesRef = FirebaseFirestore.instance.collection('cities');
    final usersRef = FirebaseFirestore.instance.collection('users');

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: citiesRef.orderBy('name').snapshots(),
      builder: (context, citySnap) {
        if (citySnap.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1A237E)),
            ),
          );
        }
        if (citySnap.hasError) {
          return _errorBox('Erreur de chargement des projets', citySnap.error.toString());
        }

        final cityDocs = citySnap.data?.docs ?? [];
        if (cityDocs.isEmpty) {
          return _emptyBox('Aucun projet trouvé');
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: cityDocs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final cityDoc = cityDocs[index];
            final cityId = cityDoc.id;
            final data = cityDoc.data();
            final cityName = (data['name'] ?? cityId) as String;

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
              child: ExpansionTile(
                leading: Container(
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
                title: Text(
                  cityName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: Color(0xFF1A237E),
                  ),
                ),
                children: [
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: usersRef
                        .where('cityId', isEqualTo: cityId)
                        .snapshots(),
                    builder: (context, userSnap) {
                      if (userSnap.connectionState == ConnectionState.waiting) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1A237E)),
                            ),
                          ),
                        );
                      }
                      if (userSnap.hasError) {
                        final error = userSnap.error.toString();
                        if (error.contains('permission-denied')) {
                          return _errorBox(
                            'Permission refusée',
                            'Le rôle manager doit avoir READ sur "users" (champs cityId, name, email...).',
                          );
                        }
                        return _errorBox('Erreur de chargement des utilisateurs', error);
                      }

                      final docs = userSnap.data?.docs ?? [];
                      if (docs.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: _emptyBox('Aucun utilisateur affecté à ce projet.'),
                        );
                      }

                      final filteredDocs = docs.where((d) {
                        final data = d.data();
                        final role = (data['role'] ?? '').toString();
                        return role != AuthService.roleAdmin;
                      }).toList();

                      if (filteredDocs.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: _emptyBox('Aucun utilisateur (hors admin) pour ce projet'),
                        );
                      }

                      final users = filteredDocs
                          .map((doc) => User.fromMap(doc.id, doc.data()))
                          .toList();

                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(8),
                        itemCount: users.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final u = users[idx];

                          return Container(
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.grey.shade200,
                              ),
                            ),
                            child: ListTile(
                              leading: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1A237E).withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.person,
                                  color: Color(0xFF1A237E),
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                u.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1A237E),
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.email, size: 12, color: Colors.grey[600]),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          u.email,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.access_time, size: 12, color: Colors.grey[600]),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${u.startWorkTime.hour.toString().padLeft(2, '0')}:'
                                            '${u.startWorkTime.minute.toString().padLeft(2, '0')}'
                                            ' - '
                                            '${u.endWorkTime.hour.toString().padLeft(2, '0')}:'
                                            '${u.endWorkTime.minute.toString().padLeft(2, '0')}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Icon(Icons.schedule, size: 12, color: Colors.grey[600]),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${u.dailyWorkHours} h/jour',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}