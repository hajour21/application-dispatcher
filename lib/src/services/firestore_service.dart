import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/city.dart';
import '../../models/user.dart';
import '../../models/work_history.dart';

// ===== Configuration du logging =====
const bool _verbose = true;

void _log(Object? msg) {
  if (kDebugMode && _verbose) {
    // ignore: avoid_print
    print(msg);
  }
}

class FirestoreService {
  final FirebaseFirestore _db;

  FirestoreService({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  // ===== STREAMS TEMPS RÉEL =====

  Stream<List<User>> streamUsers() {
    return _db
        .collection('users')
        .orderBy('name')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => User.fromMap(doc.id, doc.data())).toList());
  }

  Stream<List<City>> streamCities() {
    return _db
        .collection('cities')
        .orderBy('name')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => City.fromMap(doc.id, doc.data())).toList());
  }

  Stream<List<Map<String, dynamic>>> streamAllCityHistory() {
    return _db
        .collection('user_city_history')
        .orderBy('changedAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
      final data = doc.data();
      data['id'] = doc.id;
      return data;
    }).toList());
  }

  Stream<User?> streamUser(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return User.fromMap(doc.id, doc.data()!);
    });
  }

  Stream<List<Map<String, dynamic>>> streamUserCityHistory(String uid) {
    return _db
        .collection('user_city_history')
        .where('userId', isEqualTo: uid)
        .orderBy('changedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
      final data = doc.data();
      data['id'] = doc.id;
      return data;
    }).toList());
  }

  // ===== WORK HISTORY AVEC CALCUL CORRECT DES JOURS DE TRAVAIL =====

  Future<UserWorkHistory> getUserWorkHistory(String userId) async {
    try {
      _log('\n=== 🔍 DÉBUT getUserWorkHistory pour: $userId ===');

      // Vérifier l’utilisateur et lire sa config de travail depuis la DB
      final userDoc = await _db.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        _log('❌ Utilisateur $userId non trouvé dans Firebase');
        return UserWorkHistory.empty();
      }

      final user = User.fromMap(userId, userDoc.data()!);
      final dailyWorkHoursThreshold = user.dailyWorkHours;

      _log('⚙️ Configuration de travail pour $userId:');
      _log('   • Heure de début: ${user.formatTimeOfDay(user.startWorkTime)}');
      _log('   • Heure de fin: ${user.formatTimeOfDay(user.endWorkTime)}');
      _log('   • Seuil quotidien: ${dailyWorkHoursThreshold}h');

      // Récupérations en parallèle
      final results = await Future.wait([
        _fetchWorkdaysWithThreshold(userId, dailyWorkHoursThreshold),
        _fetchAssignments(userId),
      ], eagerError: false);

      final daily = results[0] as Map<String, double>;
      final assignments = results[1] as List<AssignmentItem>;
      final gaps = _buildAllGapsNoCondition(assignments);

      // Agrégations en mémoire (mêmes fonctionnalités)
      final totalHeures = daily.values.fold<double>(0.0, (sum, h) => sum + h);
      final joursAvecActivite = daily.length;
      final joursTravailles =
          daily.values.where((h) => h >= dailyWorkHoursThreshold).length;
      final joursPartiels = joursAvecActivite - joursTravailles;

      _log('''
🎯 RÉSULTAT FINAL pour $userId:
   • Jours avec activité: $joursAvecActivite
   • Jours travaillés (≥${dailyWorkHoursThreshold}h): $joursTravailles
   • Jours partiels: $joursPartiels
   • Affectations: ${assignments.length}
   • Intervalles: ${gaps.length}
   • Heures totales: ${totalHeures.toStringAsFixed(1)}h
   • Taux de présence: ${joursAvecActivite > 0 ? ((joursTravailles / joursAvecActivite) * 100).toStringAsFixed(1) : 0}%
''');

      return UserWorkHistory(
        daily: daily,
        totalHours: totalHeures,
        assignments: assignments,
        gaps: gaps,
        workedDays: joursTravailles,
        dailyWorkHoursThreshold: dailyWorkHoursThreshold,
      );
    } catch (e) {
      _log('❌ ERREUR CRITIQUE getUserWorkHistory pour $userId: $e');
      return UserWorkHistory.empty();
    }
  }

  Future<Map<String, double>> _fetchWorkdaysWithThreshold(
      String userId, double dailyWorkHoursThreshold) async {
    final daily = <String, double>{};

    try {
      // IMPORTANT : on trie sur 'date' (Timestamp) pour cohérence
      final querySnapshot = await _db
          .collection('workdays')
          .where('userId', isEqualTo: userId)
          .orderBy('date', descending: true)
          .limit(500)
          .get();

      _log('📋 Workdays trouvés: ${querySnapshot.docs.length}');

      int validCount = 0;
      int workedDaysCount = 0;
      int partialDaysCount = 0;

      for (final doc in querySnapshot.docs) {
        try {
          final data = doc.data();

          // Préférence forte : 'date' Timestamp ; fallback tolérant si anciens docs
          final String? ymd = _asYmdString(
            data['date'] ?? data['ymd'],
          );
          final double? hours = _asDouble(data['hours']);

          if (ymd != null && hours != null && hours > 0) {
            daily[ymd] = hours;
            validCount++;

            if (hours >= dailyWorkHoursThreshold) {
              workedDaysCount++;
              _log('   ✅ $ymd: ${hours}h → JOUR TRAVAILLÉ');
            } else {
              partialDaysCount++;
              _log('   ⚠️ $ymd: ${hours}h → Jour partiel (seuil: ${dailyWorkHoursThreshold}h)');
            }
          }
        } catch (e) {
          _log('⚠️ Erreur parsing workday ${doc.id}: $e');
        }
      }

      _log('📊 Récapitulatif workdays:');
      _log('   • Total valides: $validCount');
      _log('   • Jours travaillés: $workedDaysCount');
      _log('   • Jours partiels: $partialDaysCount');
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        _log('🔒 Permission refusée pour workdays');
      } else {
        _log('❌ Erreur récupération workdays: $e');
      }
    }

    return daily;
  }

  // ===== MÉTHODES POUR METTRE À JOUR LES HORAIRES DE TRAVAIL =====

  Future<void> updateUserWorkSchedule({
    required String userId,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
    required double dailyHours,
  }) async {
    try {
      final start = '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}';
      final end   = '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';

      await _db.collection('users').doc(userId).update({
        'startWorkTime': start, // format HH:mm garanti
        'endWorkTime': end,     // format HH:mm garanti
        'dailyWorkHours': dailyHours,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _log('✅ Horaires mis à jour pour $userId: $start - $end ($dailyHours h/jour)');
    } catch (e) {
      _log('❌ Erreur mise à jour horaires: $e');
      throw Exception('Erreur mise à jour horaires: $e');
    }
  }

  // ... [le reste des méthodes reste inchangé] ...

  Future<List<AssignmentItem>> _fetchAssignments(String userId) async {
    try {
      QuerySnapshot<Map<String, dynamic>> historySnapshot;

      try {
        historySnapshot = await _db
            .collection('user_city_history')
            .where('userId', isEqualTo: userId)
            .orderBy('changedAt', descending: false)
            .get();

        _log('📊 Historique récupéré avec changedAt: ${historySnapshot.docs.length} entrées');
      } catch (e) {
        _log('🔄 Fallback sur timestamp...');
        historySnapshot = await _db
            .collection('user_city_history')
            .where('userId', isEqualTo: userId)
            .orderBy('timestamp', descending: false)
            .get();

        _log('📊 Historique récupéré avec timestamp: ${historySnapshot.docs.length} entrées');
      }

      if (historySnapshot.docs.isEmpty) {
        _log('ℹ️ Aucune entrée d\'historique trouvée pour l\'utilisateur');
        return [];
      }

      final assignments = _buildRealAssignmentsFromHistory(
        historySnapshot.docs.map((e) => e.data()).toList(),
      );

      _log('🏙️ Affectations reconstruites: ${assignments.length}');
      return assignments;
    } catch (e) {
      if (e is FirebaseException) {
        if (e.code == 'permission-denied') {
          _log('🔒 Permission refusée pour user_city_history');
        } else if (e.code == 'not-found') {
          _log('📭 Collection user_city_history non trouvée');
        }
      } else {
        _log('❌ Erreur récupération historique: $e');
      }
      return [];
    }
  }

  List<AssignmentItem> _buildRealAssignmentsFromHistory(
      List<Map<String, dynamic>> rawHistory) {
    final validEntries = <Map<String, dynamic>>[];

    for (final entry in rawHistory) {
      try {
        final timestamp = _asDateTime(entry['changedAt'] ?? entry['timestamp']);
        final action = (entry['action'] ?? '').toString().toLowerCase();
        final cityName = (entry['newCityName'] ?? 'Ville inconnue').toString();
        final cityId = (entry['newCityId'] ?? '').toString();

        if (timestamp != null &&
            (action == 'assigned' || action == 'moved' || action == 'removed')) {
          validEntries.add({
            'timestamp': timestamp,
            'action': action,
            'cityName': cityName,
            'cityId': cityId,
          });
        }
      } catch (e) {
        _log('⚠️ Entrée d\'historique invalide ignorée: $e');
      }
    }

    if (validEntries.isEmpty) {
      _log('ℹ️ Aucune entrée d\'historique valide trouvée');
      return [];
    }

    validEntries.sort((a, b) => (a['timestamp'] as DateTime).compareTo(b['timestamp'] as DateTime));
    _log('📈 Entrées valides après filtrage: ${validEntries.length}');

    final assignments = <AssignmentItem>[];
    DateTime? currentStart;
    String? currentCityId;
    String? currentCityName;

    for (final entry in validEntries) {
      final action = entry['action'] as String;
      final timestamp = entry['timestamp'] as DateTime;
      final cityName = entry['cityName'] as String;
      final cityId = entry['cityId'] as String;

      _log('   ➡️ $action à $cityName (${_formatDateForLog(timestamp)})');

      if (action == 'assigned' || action == 'moved') {
        if (currentStart != null && currentCityId != null) {
          assignments.add(AssignmentItem(
            cityId: currentCityId!,
            cityName: currentCityName!,
            startAt: currentStart!,
            endAt: timestamp, // clôture propre à l'instant du move
          ));
          _log('     🔚 Affectation terminée: $currentCityName');
        }

        currentStart = timestamp;
        currentCityId = cityId;
        currentCityName = cityName;
        _log('     🔛 Nouvelle affectation: $cityName');
      } else if (action == 'removed') {
        if (currentStart != null && currentCityId != null) {
          assignments.add(AssignmentItem(
            cityId: currentCityId!,
            cityName: currentCityName!,
            startAt: currentStart!,
            endAt: timestamp,
          ));
          _log('     🔚 Affectation retirée: $currentCityName');
        }
        currentStart = null;
        currentCityId = null;
        currentCityName = null;
      }
    }

    if (currentStart != null && currentCityId != null) {
      assignments.add(AssignmentItem(
        cityId: currentCityId!,
        cityName: currentCityName!,
        startAt: currentStart!,
        endAt: null, // en cours
      ));
      _log('     🟢 Affectation en cours: $currentCityName');
    }

    return assignments;
  }

  List<AssignmentGap> _buildAllGapsNoCondition(List<AssignmentItem> assignments) {
    final gaps = <AssignmentGap>[];

    if (assignments.length < 2) {
      _log('ℹ️ ${assignments.length} affectation(s) - 0 intervalle créé');
      return gaps;
    }

    _log('\n🔍 CALCUL DES INTERVALLES:');

    final sorted = List<AssignmentItem>.from(assignments)
      ..sort((a, b) => a.startAt.compareTo(b.startAt));

    for (var i = 0; i < sorted.length - 1; i++) {
      final current = sorted[i];
      final next = sorted[i + 1];

      // Si endAt est null sur un segment non terminal, c’est incohérent : on force endAt = next.startAt
      final currentEnd = current.endAt ?? next.startAt;
      final nextStart = next.startAt;

      final duration = nextStart.difference(currentEnd);
      final hours = duration.inMinutes / 60.0;
      final roundedHours = (hours * 100).round() / 100.0;

      final gap = AssignmentGap(
        fromCity: current.cityName,
        toCity: next.cityName,
        fromDate: currentEnd,
        toDate: nextStart,
        hours: roundedHours,
      );

      gaps.add(gap);

      _log('''
   📊 Intervalle ${i + 1}: ${current.cityName} → ${next.cityName}
      • Heures: ${roundedHours.toStringAsFixed(2)}h
      • Période: ${_formatDateForLog(currentEnd)} → ${_formatDateForLog(nextStart)}
      • Type: ${_getGapType(duration)}
''');
    }

    return gaps;
  }

  Future<String?> getLastAssignmentDeltaText(String userId) async {
    try {
      final history = await getUserWorkHistory(userId);

      if (history.gaps.isEmpty) {
        if (history.assignments.isEmpty) {
          return 'Δ: Aucune affectation';
        } else if (history.assignments.length == 1) {
          final assignment = history.assignments.first;
          return 'Δ: ${assignment.cityName} (actuel)';
        } else {
          return 'Δ: Aucun intervalle';
        }
      }

      final lastGap = history.gaps.last;
      return 'Δ: ${lastGap.fromCity}→${lastGap.toCity} = ${lastGap.hours.toStringAsFixed(1)}h';
    } catch (e) {
      _log('❌ Erreur dans getLastAssignmentDeltaText: $e');
      return 'Δ: Erreur';
    }
  }

  // ... [les autres méthodes restent inchangées] ...

  Future<List<Map<String, dynamic>>> getAllCityHistory() async {
    try {
      final snapshot = await _db
          .collection('user_city_history')
          .orderBy('changedAt', descending: true)
          .limit(100)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      _log('❌ Erreur récupération historique global: $e');
      return [];
    }
  }

  Future<String?> getCityNameById(String cityId) async {
    try {
      if (cityId.isEmpty) return null;
      final doc = await _db.collection('cities').doc(cityId).get();
      final data = doc.data();
      if (doc.exists && data != null) {
        final dynamic name = data['name'];
        return (name is String && name.trim().isNotEmpty) ? name as String : null;
      }
      return null;
    } catch (e) {
      _log('❌ Erreur récupération ville: $e');
      return null;
    }
  }

  Future<String?> getCityName(String? cityId) async {
    if (cityId == null || cityId.isEmpty) return null;
    return getCityNameById(cityId);
  }

  Future<void> addUser(User user) async {
    // Conserve le comportement existant : id auto-généré
    final ref = _db.collection('users').doc();
    await ref.set(user.toMap());
  }

  Future<void> deleteUser(String userId) async {
    await _db.collection('users').doc(userId).delete();
  }

  Future<void> updateUserCity(String userId, String? cityId) async {
    await _db.collection('users').doc(userId).update({
      'cityId': cityId ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateUserCityWithHistory({
    required String userId,
    required String? newCityId,
    required String changedBy,
  }) async {
    try {
      final userDoc = _db.collection('users').doc(userId);
      final cityHistoryRef = _db.collection('user_city_history').doc();

      final userSnapshot = await userDoc.get();
      if (!userSnapshot.exists) {
        throw Exception('Utilisateur non trouvé');
      }

      final userData = userSnapshot.data()!;
      final currentCityId = userData['cityId'] as String?;
      final userName = (userData['name'] as String?) ?? 'Utilisateur inconnu';
      final userEmail = (userData['email'] as String?) ?? 'Email inconnu';

      String? currentCityName = await getCityNameById(currentCityId ?? '');
      String? newCityName = await getCityNameById(newCityId ?? '');

      final action = _getActionType(currentCityId, newCityId);
      final actionDescription = _getActionDescription(
        action,
        userName,
        currentCityName,
        newCityName,
      );

      final batch = _db.batch();

      batch.update(userDoc, {
        'cityId': newCityId ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      batch.set(cityHistoryRef, {
        'id': cityHistoryRef.id,
        'userId': userId,
        'userName': userName,
        'userEmail': userEmail,
        'previousCityId': currentCityId,
        'previousCityName': currentCityName,
        'newCityId': newCityId,
        'newCityName': newCityName,
        'changedBy': changedBy,
        'changedAt': FieldValue.serverTimestamp(), // horodatage canonique
        'action': action,
        'actionDescription': actionDescription,
        'timestamp': FieldValue.serverTimestamp(),  // conservé pour compatibilité
      });

      await batch.commit();
      _log('✅ Historique mis à jour pour $userName: $actionDescription');
    } catch (e) {
      _log('❌ Erreur mise à jour ville avec historique: $e');
      throw Exception('Erreur mise à jour ville avec historique: $e');
    }
  }

  Future<void> addCity(String name) async {
    await _db.collection('cities').add({
      'name': name,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteCity(String cityId) async {
    await _db.collection('cities').doc(cityId).delete();
  }

  String _getActionType(String? previousCityId, String? newCityId) {
    final hasPrevious = previousCityId != null && previousCityId.isNotEmpty;
    final hasNew = newCityId != null && newCityId.isNotEmpty;

    if (!hasPrevious && hasNew) {
      return 'assigned';
    }
    if (hasPrevious && !hasNew) {
      return 'removed';
    }
    if (hasPrevious && hasNew) {
      return 'moved';
    }
    return 'unknown';
  }

  String _getActionDescription(
      String action,
      String userName,
      String? previousCity,
      String? newCity,
      ) {
    switch (action) {
      case 'assigned':
        return '$userName a été assigné à ${newCity ?? "une ville"}';
      case 'removed':
        return '$userName a été retiré de ${previousCity ?? "sa ville"}';
      case 'moved':
        return '$userName a été déplacé de ${previousCity ?? "une ville"} vers ${newCity ?? "une ville"}';
      default:
        return 'Action inconnue pour $userName';
    }
  }

  String _getGapType(Duration duration) {
    final hours = duration.inMinutes / 60.0;
    if (hours > 0) return 'ÉCART RÉEL (+${hours.toStringAsFixed(1)}h)';
    if (hours == 0) return 'TRANSITION CONTINUE (0h)';
    return 'CHEVAUCHEMENT (${hours.toStringAsFixed(1)}h)';
  }

  String? _asYmdString(dynamic raw) {
    if (raw == null) return null;

    DateTime? dateTime;
    if (raw is String) {
      // Si déjà au format YYYY-MM-DD, réutilise tel quel
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)) return raw;
      dateTime = DateTime.tryParse(raw);
    } else if (raw is Timestamp) {
      dateTime = raw.toDate();
    } else if (raw is DateTime) {
      dateTime = raw;
    }

    if (dateTime == null) return null;
    return DateFormat('yyyy-MM-dd').format(dateTime);
  }

  double? _asDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is double) return raw;
    if (raw is int) return raw.toDouble();
    if (raw is String) return double.tryParse(raw);
    return null;
  }

  DateTime? _asDateTime(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  String _formatDateForLog(DateTime dateTime) {
    // Garde la date lisible ; si tu veux l’heure, utilise HH:mm
    return '${dateTime.day.toString().padLeft(2, '0')}/'
        '${dateTime.month.toString().padLeft(2, '0')}/'
        '${dateTime.year}';
  }

  Future<void> debugUserData(String userId) async {
    _log('\n=== 🔍 DIAGNOSTIC COMPLET pour $userId ===');

    try {
      final userDoc = await _db.collection('users').doc(userId).get();
      _log('👤 Utilisateur: ${userDoc.exists ? "EXISTE" : "NEXISTE PAS"}');
      if (userDoc.exists) {
        final userData = userDoc.data()!;
        _log('   • Nom: ${userData['name']}');
        _log('   • Email: ${userData['email']}');
        _log('   • Ville: ${userData['cityId']}');
        _log('   • Horaire début: ${userData['startWorkTime']}');
        _log('   • Horaire fin: ${userData['endWorkTime']}');
        _log('   • Heures/jour: ${userData['dailyWorkHours']}');
      }

      final workdaysSnap =
      await _db.collection('workdays').where('userId', isEqualTo: userId).limit(10).get();
      _log('📋 Workdays: ${workdaysSnap.docs.length}');
      for (final doc in workdaysSnap.docs) {
        final data = doc.data();
        _log('   - ${_asYmdString(data['date'] ?? data['ymd'])}: ${data['hours']}h');
      }

      final historySnap =
      await _db.collection('user_city_history').where('userId', isEqualTo: userId).limit(10).get();
      _log('🏙️ Historique: ${historySnap.docs.length}');
      for (final doc in historySnap.docs) {
        final data = doc.data();
        _log('   - ${data['action']} -> ${data['newCityName']} à ${data['changedAt']}');
      }

      _log('=== FIN DIAGNOSTIC ===\n');
    } catch (e) {
      _log('❌ Erreur diagnostic: $e');
    }
  }
}
