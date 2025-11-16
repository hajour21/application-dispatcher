import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'notification_service.dart';

class AuthService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  final NotificationService _notificationService = NotificationService();

  // --- Rôles (constants) ---
  static const String roleUser = 'user';
  static const String roleManager = 'manager';
  static const String roleAdmin = 'admin';

  // ========= AUTH =========

  /// Inscription (manager uniquement)
  Future<User?> registerManager({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final uid = cred.user!.uid;

      await _db.collection('users').doc(uid).set({
        'id': uid,
        'email': email,
        'emailLower': email.trim().toLowerCase(),
        'name': name,
        'phone': phone,
        'role': roleManager,            // <-- manager
        'cityId': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return cred.user;
    } catch (e) {
      throw Exception('Erreur inscription manager: $e');
    }
  }

  // Login
  Future<User?> login({required String email, required String password}) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return cred.user;
  }

  Future<void> logout() => _auth.signOut();

  // ========= UTILISATEUR COURANT =========

  Future<Map<String, dynamic>?> getCurrentUserData() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    final doc = await _db.collection('users').doc(user.uid).get();
    return doc.data();
  }

  Future<String?> getCurrentUserRole() async {
    final data = await getCurrentUserData();
    return data?['role'] as String?;
  }

  Future<bool> isAdmin() async => (await getCurrentUserRole()) == roleAdmin;

  // ========= RECHERCHE / DISTINCTION PAR E-MAIL =========

  // Exact (insensible à la casse)
  Future<Map<String, dynamic>?> getUserByEmail(String email) async {
    final q = await _db
        .collection('users')
        .where('emailLower', isEqualTo: email.trim().toLowerCase())
        .limit(1)
        .get();

    if (q.docs.isEmpty) return null;
    final data = q.docs.first.data();
    data['id'] = q.docs.first.id;
    return data;
  }

  // Stream exact (live)
  Stream<Map<String, dynamic>?> streamUserByEmail(String email) {
    return _db
        .collection('users')
        .where('emailLower', isEqualTo: email.trim().toLowerCase())
        .limit(1)
        .snapshots()
        .map((snap) {
      if (snap.docs.isEmpty) return null;
      final d = snap.docs.first.data();
      return {...d, 'id': snap.docs.first.id};
    });
  }

  // Recherche par préfixe (auto-complétion)
  Future<List<Map<String, dynamic>>> searchUsersByEmailPrefix(
      String prefix, {
        int limit = 20,
      }) async {
    final start = prefix.trim().toLowerCase();
    if (start.isEmpty) return [];

    final q = await _db
        .collection('users')
        .orderBy('emailLower') // nécessite un index simple
        .startAt([start])
        .endAt(['$start\uf8ff'])
        .limit(limit)
        .get();

    return q.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList();
  }

  // Stream de recherche par préfixe
  Stream<List<Map<String, dynamic>>> streamUsersByEmailPrefix(
      String prefix, {
        int limit = 20,
      }) {
    final start = prefix.trim().toLowerCase();
    if (start.isEmpty) return const Stream.empty();

    return _db
        .collection('users')
        .orderBy('emailLower')
        .startAt([start])
        .endAt(['$start\uf8ff'])
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  }

  // ========= REQUÊTES PAR RÔLE =========

  // Tous les "users" (comme avant)
  Future<List<Map<String, dynamic>>> getAllUsers() async {
    return getUsersByRole(roleUser);
  }

  // Tous les managers
  Future<List<Map<String, dynamic>>> getAllManagers() async {
    return getUsersByRole(roleManager);
  }

  // Général : par rôle
  Future<List<Map<String, dynamic>>> getUsersByRole(String role) async {
    final snapshot = await _db
        .collection('users')
        .where('role', isEqualTo: role)
        .orderBy('name')
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      data['id'] = doc.id;
      return data;
    }).toList();
  }

  // Streams par rôle
  Stream<List<Map<String, dynamic>>> streamUsers() {
    // garde le stream historique pour 'user'
    return streamUsersByRole(roleUser);
  }

  Stream<List<Map<String, dynamic>>> streamManagers() {
    return streamUsersByRole(roleManager);
  }

  Stream<List<Map<String, dynamic>>> streamUsersByRole(String role) {
    return _db
        .collection('users')
        .where('role', isEqualTo: role)
        .orderBy('name')
        .snapshots()
        .map((s) => s.docs.map((d) {
      final data = d.data();
      data['id'] = d.id;
      return data;
    }).toList());
  }

  // ========= CHANGEMENT DE RÔLE =========

  Future<void> setUserRole({
    required String userId,
    required String role,
  }) async {
    await _db.collection('users').doc(userId).update({
      'role': role,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> promoteToManager(String userId) =>
      setUserRole(userId: userId, role: roleManager);

  Future<void> demoteToUser(String userId) =>
      setUserRole(userId: userId, role: roleUser);

  // Par e-mail
  Future<void> setUserRoleByEmail({
    required String email,
    required String role,
  }) async {
    final user = await getUserByEmail(email);
    if (user == null) {
      throw Exception('Utilisateur introuvable pour $email');
    }
    await setUserRole(userId: user['id'] as String, role: role);
  }

  Future<void> promoteToManagerByEmail(String email) =>
      setUserRoleByEmail(email: email, role: roleManager);

  Future<void> demoteToUserByEmail(String email) =>
      setUserRoleByEmail(email: email, role: roleUser);

  // ========= VILLES =========

  // Récupérer la ville d'un utilisateur (ancienne méthode - compat)
  Future<String?> getUserCity(String userId) async {
    final snapshot = await _db
        .collection('cities')
        .where('userIds', arrayContains: userId)
        .get();

    if (snapshot.docs.isNotEmpty) {
      return snapshot.docs.first.data()['name'];
    }
    return null;
  }

  // Récupérer le nom de la ville par son ID
  Future<String?> getCityNameById(String cityId) async {
    try {
      if (cityId.isEmpty) return null;
      final doc = await _db.collection('cities').doc(cityId).get();
      if (doc.exists) {
        return doc.data()?['name'] as String?;
      }
      return null;
    } catch (e) {
      print('❌ Erreur lors de la récupération de la ville: $e');
      return null;
    }
  }

  // Mettre à jour la ville d'un utilisateur
  Future<void> updateUserCity(String userId, String cityId) async {
    try {
      await _db.collection('users').doc(userId).update({
        'cityId': cityId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('❌ Erreur mise à jour ville utilisateur: $e');
      throw Exception('Erreur mise à jour ville utilisateur: $e');
    }
  }

  // Ajouter un utilisateur à une ville (ancienne méthode)
  Future<void> addUserToCity(String userId, String cityId) async {
    final cityRef = _db.collection('cities').doc(cityId);

    await _db.runTransaction((transaction) async {
      final cityDoc = await transaction.get(cityRef);
      if (cityDoc.exists) {
        final currentUserIds =
        List<String>.from(cityDoc.data()!['userIds'] ?? []);
        if (!currentUserIds.contains(userId)) {
          currentUserIds.add(userId);
          transaction.update(cityRef, {'userIds': currentUserIds});
        }
      }
    });

    await updateUserCity(userId, cityId);
  }

  // Retirer un utilisateur de toutes les villes
  Future<void> removeUserFromCities(String userId) async {
    final cities = await _db.collection('cities').get();

    final batch = _db.batch();
    for (final city in cities.docs) {
      final currentUserIds = List<String>.from(city.data()['userIds'] ?? []);
      if (currentUserIds.contains(userId)) {
        currentUserIds.remove(userId);
        batch.update(city.reference, {'userIds': currentUserIds});
      }
    }
    await batch.commit();

    await _db.collection('users').doc(userId).update({
      'cityId': '',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Déplacer un utilisateur d'une ville à une autre
  Future<void> moveUserToCity(String userId, String newCityId) async {
    await removeUserFromCities(userId);
    await addUserToCity(userId, newCityId);
  }

  // Assigner une ville par e-mail
  Future<void> assignUserCityByEmail({
    required String email,
    required String cityId,
  }) async {
    final user = await getUserByEmail(email);
    if (user == null) {
      throw Exception('Utilisateur introuvable pour $email');
    }
    await updateUserCity(user['id'] as String, cityId);
  }

  // Créer une nouvelle ville
  Future<void> createCity(String cityName) async {
    await _db.collection('cities').add({
      'name': cityName,
      'userIds': [],
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Récupérer les données d'une ville par son ID
  Future<Map<String, dynamic>?> getCityById(String cityId) async {
    try {
      if (cityId.isEmpty) return null;
      final doc = await _db.collection('cities').doc(cityId).get();

      if (doc.exists) {
        final data = doc.data();
        data!['id'] = doc.id;
        return data;
      }
      return null;
    } catch (e) {
      print('❌ Erreur récupération ville par ID: $e');
      return null;
    }
  }

  // Supprimer une ville
  Future<void> deleteCity(String cityId) async {
    try {
      final city = await getCityById(cityId);
      final userIds = List<String>.from(city?['userIds'] ?? []);

      for (final userId in userIds) {
        await _db.collection('users').doc(userId).update({
          'cityId': '',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await _db.collection('cities').doc(cityId).delete();
    } catch (e) {
      print('❌ Erreur suppression ville: $e');
      throw Exception('Erreur suppression ville: $e');
    }
  }

  // ========= HISTORIQUE DES VILLES / NOTIFS =========

  Future<List<Map<String, dynamic>>> getAllCityHistory() async {
    try {
      final snapshot = await _db
          .collection('cityHistory')
          .orderBy('timestamp', descending: true)
          .limit(100)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      print('❌ Erreur récupération historique global: $e');
      return [];
    }
  }

  Stream<List<Map<String, dynamic>>> streamAllCityHistory() {
    return _db
        .collection('cityHistory')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return {...data, 'id': doc.id};
    })
        .toList());
  }

  // Historique d'un utilisateur spécifique (sous-collection)
  Stream<List<Map<String, dynamic>>> streamUserCityHistory(String userId) {
    return _db
        .collection('users')
        .doc(userId)
        .collection('cityHistory')
        .orderBy('at', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
      final data = doc.data();
      data['id'] = doc.id;
      return data;
    }).toList());
  }

  // Historique global + notification lors d’une affectation
  Future<void> assignUserToCityWithHistory({
    required String userId,
    required String cityId,
    required String cityName,
    required String adminName,
  }) async {
    try {
      final userDoc = await _db.collection('users').doc(userId).get();
      final previousCityId = userDoc.data()?['cityId'] as String?;
      final previousCityName = await getCityNameById(previousCityId ?? '');
      final userName = userDoc.data()?['name'] as String? ?? 'Utilisateur';

      // 1. Mettre à jour l'utilisateur
      await updateUserCity(userId, cityId);

      // 2. Ajouter à l'historique
      await _db.collection('cityHistory').add({
        'userId': userId,
        'userName': userName,
        'cityId': cityId,
        'cityName': cityName,
        'previousCityId': previousCityId,
        'previousCityName': previousCityName,
        'assignedBy': adminName,
        'timestamp': FieldValue.serverTimestamp(),
        'type': previousCityId == null ? 'new_assignment' : 'city_change',
      });

      // 3. Envoyer la notification
      await _notificationService.sendAssignmentNotification(
        userId: userId,
        userName: userName,
        cityName: cityName,
        previousCity: previousCityName ?? 'Aucune',
        isNewAssignment: previousCityId == null,
      );

      print('✅ Utilisateur $userName assigné à $cityName avec notification');
    } catch (e) {
      print('❌ Erreur lors de l\'affectation: $e');
      throw Exception('Erreur affectation utilisateur: $e');
    }
  }

  // ========= NOTIFICATIONS =========

  Stream<List<Map<String, dynamic>>> getUserNotifications() {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return Stream.value([]);

    return _db
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return {...data, 'id': doc.id};
    })
        .toList());
  }

  // ========= VILLES (liste/stream) =========

  Future<List<Map<String, dynamic>>> getAllCities() async {
    final snapshot = await _db.collection('cities').get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      data['id'] = doc.id;
      return data;
    }).toList();
  }

  Stream<List<Map<String, dynamic>>> streamCities() {
    return _db
        .collection('cities')
        .orderBy('name')
        .snapshots()
        .map((s) => s.docs.map((d) {
      final data = d.data();
      data['id'] = d.id;
      return data;
    }).toList());
  }

  Future<bool> hasUserCityAssigned(String userId) async {
    try {
      final userData = await _db.collection('users').doc(userId).get();
      final cityId = userData.data()?['cityId'] as String?;
      return cityId != null && cityId.isNotEmpty;
    } catch (e) {
      print('❌ Erreur vérification ville assignée: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getUsersByCity(String cityId) async {
    try {
      final snapshot = await _db
          .collection('users')
          .where('cityId', isEqualTo: cityId)
          .orderBy('name')
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      print('❌ Erreur récupération utilisateurs par ville: $e');
      return [];
    }
  }

  // ========= ADMIN PAR DÉFAUT =========

  Future<void> createDefaultAdmin({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    try {
      final existing = await _db
          .collection('users')
          .where('role', isEqualTo: roleAdmin)
          .limit(1)
          .get();

      if (existing.docs.isNotEmpty) {
        print('✅ Admin existe déjà');
        return;
      }

      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final uid = cred.user!.uid;

      await _db.collection('users').doc(uid).set({
        'id': uid,
        'email': email,
        'emailLower': email.trim().toLowerCase(),
        'name': name,
        'phone': phone,
        'role': roleAdmin,
        'cityId': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      print('✅ Compte admin créé');
    } catch (e) {
      print('❌ Erreur création admin: $e');
      throw Exception('Erreur création admin: $e');
    }
  }

  // ========= AUTH STATE =========

  Stream<User?> get authStateChanges => _auth.authStateChanges();
}
