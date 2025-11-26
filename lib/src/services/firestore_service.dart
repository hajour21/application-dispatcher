import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart' as fa;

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

  // ===== PLAGE DE TRAVAIL FIXE =====
  static const TimeOfDay _workDayStart = TimeOfDay(hour: 8, minute: 0);
  static const TimeOfDay _workDayEnd = TimeOfDay(hour: 17, minute: 0);
  static const double _defaultDailyHours = 8.0; // 8h-17h = 9 heures

  FirestoreService({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  // ===== MÉTHODES POUR CALCULER LES HEURES DANS LA PLAGE 8H-17H =====

  /// Calcule les heures de travail effectuées uniquement entre 8h et 17h
  double calculateWorkHoursInRange(DateTime start, DateTime end) {
    double totalHours = 0.0;

    // Si c'est le même jour
    if (_isSameDay(start, end)) {
      totalHours = _calculateSameDayHours(start, end);
    } else {
      // Pour plusieurs jours, calculer jour par jour
      DateTime currentDay = DateTime(start.year, start.month, start.day);
      final lastDay = DateTime(end.year, end.month, end.day);

      while (currentDay.isBefore(lastDay) || currentDay.isAtSameMomentAs(lastDay)) {
        if (currentDay.weekday >= DateTime.monday && currentDay.weekday <= DateTime.friday) {
          if (currentDay.isAtSameMomentAs(DateTime(start.year, start.month, start.day))) {
            // Premier jour - de l'heure de début à 17h
            totalHours += _calculateSameDayHours(start, DateTime(start.year, start.month, start.day, 17, 0));
          } else if (currentDay.isAtSameMomentAs(lastDay)) {
            // Dernier jour - de 8h à l'heure de fin
            totalHours += _calculateSameDayHours(DateTime(end.year, end.month, end.day, 8, 0), end);
          } else {
            // Jours complets entre les deux
            totalHours += _defaultDailyHours;
          }
        }
        currentDay = currentDay.add(const Duration(days: 1));
      }
    }

    return totalHours;
  }

  /// Calcule les heures pour une plage horaire le même jour
  double _calculateSameDayHours(DateTime start, DateTime end) {
    // Début et fin de la journée de travail
    final workStart = DateTime(
      start.year,
      start.month,
      start.day,
      _workDayStart.hour,
      _workDayStart.minute,
    );
    final workEnd = DateTime(
      start.year,
      start.month,
      start.day,
      _workDayEnd.hour,
      _workDayEnd.minute,
    );

    // Ajuster les heures de début et fin pour qu'elles soient dans la plage 8h-17h
    DateTime effectiveStart = start.isBefore(workStart) ? workStart : start;
    DateTime effectiveEnd = end.isAfter(workEnd) ? workEnd : end;

    // Vérifier que effectiveStart est avant effectiveEnd
    if (effectiveStart.isAfter(effectiveEnd)) {
      return 0.0;
    }

    // Calculer la durée en heures
    final duration = effectiveEnd.difference(effectiveStart);
    final hours = duration.inMinutes / 60.0;

    // ✅ Ne jamais dépasser 8h sur une journée
    if (hours <= 0) return 0.0;
    return math.min(hours, _defaultDailyHours);
  }


  /// Vérifie si deux dates sont le même jour
  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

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

  Stream<List<Map<String, dynamic>>> getGlobalCityHistory({DateTime? day}) {
    Stream<QuerySnapshot<Map<String, dynamic>>> stream = _db
        .collection('user_city_history')
        .orderBy('timestamp', descending: true)
        .limit(400)
        .snapshots();

    return stream.map((snapshot) {
      final events = <Map<String, dynamic>>[];

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final ts = data['timestamp'];
        if (ts == null || ts is! Timestamp) continue;

        if (day != null) {
          final d = ts.toDate();
          final sameDay = d.year == day.year && d.month == day.month && d.day == day.day;
          if (!sameDay) continue;
        }

        events.add({...data, '_ts': ts});
      }

      return events;
    });
  }

  Stream<List<Map<String, dynamic>>> getCitiesWithUsers() {
    return FirebaseFirestore.instance.collection('cities').snapshots().asyncMap(
          (citiesSnap) async {
        final List<Map<String, dynamic>> result = [];
        for (final cityDoc in citiesSnap.docs) {
          final usersSnap = await FirebaseFirestore.instance
              .collection('users')
              .where('cityId', isEqualTo: cityDoc.id)
              .get();
          result.add({
            'name': cityDoc['name'],
            'users': usersSnap.docs.map((d) => d.data()).toList(),
          });
        }
        return result;
      },
    );
  }

  // ===== WORK HISTORY AVEC CALCUL CORRECT DES JOURS DE TRAVAIL =====

  Future<UserWorkHistory> getUserWorkHistory(String userId) async {
    try {
      _log('\n=== 🔍 DÉBUT getUserWorkHistory pour: $userId ===');

      // Vérifier l'utilisateur et lire sa config de travail depuis la DB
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
        _fetchDailyHoursFromHistory(userId, dailyWorkHoursThreshold),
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

  Future<void> updateUserDailyHours(String userId, double dailyHours) async {
    try {
      await _db.collection('users').doc(userId).update({
        'dailyWorkHours': dailyHours,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _log('✅ dailyWorkHours mis à jour pour $userId: $dailyHours h/jour');
    } catch (e) {
      _log('❌ Erreur updateUserDailyHours: $e');
      throw Exception('Erreur updateUserDailyHours: $e');
    }
  }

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
        _log('ℹ️ Aucune entrée dhistorique trouvée pour lutilisateur');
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

        // CORRECTION : Utiliser previousCityName pour les actions 'removed'
        final cityName = (action == 'removed'
            ? entry['previousCityName']
            : entry['newCityName']) ?? 'Ville inconnue';

        final cityId = (action == 'removed'
            ? entry['previousCityId']
            : entry['newCityId']) ?? '';

        if (timestamp != null && cityName != 'Ville inconnue' && cityName.isNotEmpty) {
          validEntries.add({
            'timestamp': timestamp,
            'action': action,
            'cityName': cityName.toString(),
            'cityId': cityId.toString(),
          });
        }
      } catch (e) {
        _log('⚠️ Entrée dhistorique invalide ignorée: $e');
        }
        }

            if (validEntries.isEmpty) {
          _log('ℹ️ Aucune entrée dhistorique valide trouvée');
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
    // Clôturer l'affectation précédente si elle existe
    if (currentStart != null && currentCityId != null) {
    assignments.add(AssignmentItem(
    cityId: currentCityId!,
    cityName: currentCityName!,
    startAt: currentStart!,
    endAt: timestamp,
    ));
    _log('     🔚 Affectation terminée: $currentCityName');
    }

    // Commencer une nouvelle affectation
    currentStart = timestamp;
    currentCityId = cityId;
    currentCityName = cityName;
    _log('     🔛 Nouvelle affectation: $cityName');

    } else if (action == 'removed') {
    // CORRECTION : Pour "removed", on clôture l'affectation en cours
    if (currentStart != null && currentCityId != null) {
    assignments.add(AssignmentItem(
    cityId: currentCityId!,
    cityName: currentCityName!,
    startAt: currentStart!,
    endAt: timestamp,
    ));
    _log('     🔚 Affectation retirée: $currentCityName');
    }
    // Réinitialiser pour la prochaine affectation
    currentStart = null;
    currentCityId = null;
    currentCityName = null;
    }
    }

    // Ajouter l'affectation en cours seulement si elle n'a pas été "removed"
    if (currentStart != null && currentCityId != null) {
    assignments.add(AssignmentItem(
    cityId: currentCityId!,
    cityName: currentCityName!,
    startAt: currentStart!,
    endAt: null, // en cours
    ));
    _log('     🟢 Affectation en cours: $currentCityName');
    }

    _log('🎯 Total des affectations reconstruites: ${assignments.length}');
    return assignments;
  }

  List<AssignmentGap> _buildAllGapsNoCondition(List<AssignmentItem> assignments) {
    final gaps = <AssignmentGap>[];

    if (assignments.isEmpty) {
      _log('ℹ️ Aucune affectation - 0 période créée');
      return gaps;
    }

    _log('\n🔍 CALCUL DES PÉRIODES DAFFECTATION (durée brute, sans 8h-17h):');

    final sorted = List<AssignmentItem>.from(assignments)
      ..sort((a, b) => a.startAt.compareTo(b.startAt));

    for (var i = 0; i < sorted.length; i++) {
      final assignment = sorted[i];

      final startDate = assignment.startAt;
      final endDate = assignment.endAt ?? DateTime.now();

      if (endDate.isBefore(startDate)) {
        _log('   ⚠️ Période invalide ignorée: ${assignment.cityName}');
        continue;
      }

      // 🔵 Durée brute entre début et fin
      final duration = endDate.difference(startDate);
      final hours = duration.inMinutes / 60.0;
      final roundedHours = (hours * 100).round() / 100.0;

      final daysCount = _calculateWorkingDaysCount(startDate, endDate);

      String nextCity = 'Actuel';
      if (i < sorted.length - 1) {
        nextCity = sorted[i + 1].cityName;
      } else if (assignment.endAt != null) {
        nextCity = 'Aucune';
      }

      final gap = AssignmentGap(
        fromCity: assignment.cityName,
        toCity: nextCity,
        fromDate: startDate,
        toDate: endDate,
        hours: roundedHours,
      );

      gaps.add(gap);

      _log('''
   📊 Période ${i + 1}: ${assignment.cityName}
      • Jours (lun–ven): $daysCount jours
      • Heures totales: ${roundedHours.toStringAsFixed(1)}h
      • Heures moyennes/jour: ${daysCount > 0 ? (roundedHours / daysCount).toStringAsFixed(1) : 0}h/jour
      • Début: ${_formatDateForLog(startDate)}
      • Fin: ${_formatDateForLog(endDate)}${assignment.endAt == null ? ' (EN COURS)' : ''}
      • Statut: ${assignment.endAt == null ? 'En cours' : 'Terminée'}
''');
    }

    _log('✅ Total des périodes daffectation: ${gaps.length}');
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
          final duration = (assignment.endAt ?? DateTime.now()).difference(assignment.startAt);
          final hours = duration.inMinutes / 60.0;
          return 'Δ: ${assignment.cityName} (${hours.toStringAsFixed(1)}h)';
        } else {
          return 'Δ: ${history.assignments.length} affectations';
        }
      }

      // Afficher la dernière période d'affectation
      final lastGap = history.gaps.last;
      if (lastGap.toCity == 'Actuel') {
        return 'Δ: ${lastGap.fromCity} (${lastGap.hours.toStringAsFixed(1)}h)';
      } else {
        return 'Δ: ${lastGap.fromCity}→${lastGap.toCity}';
      }
    } catch (e) {
      _log('❌ Erreur dans getLastAssignmentDeltaText: $e');
      return 'Δ: Erreur';
    }
  }

  Future<List<Map<String, dynamic>>> getAllCityHistory() async {
    try {
      final snapshot = await _db
          .collection('user_city_history')
          .orderBy('changedAt', descending: true)
          .limit(1000)
          .get();

      print("📊 getAllCityHistory - Documents trouvés: ${snapshot.docs.length}");

      return snapshot.docs.map((doc) {
        final data = doc.data();

        // On récupère les heures de façon robuste
        final double hours =
            _asDouble(data['hours'] ?? data['dailyWorkHours']) ?? 0.0;

        return {
          "date": data['changedAt'] ?? data['timestamp'],
          "city": data['newCityName'] ?? data['previousCityName'] ?? '',
          "userName": data['userName'] ?? '',
          "userId": data['userId'] ?? '',
          "action": data['action'] ?? '',
          "changedBy": data['changedBy'] ?? '',
          "hours": hours,           // 🔹 important pour ExportPage
          "id": doc.id,
        };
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
    try {
      final ref = _db.collection('users').doc();

      // UID de l'admin connecté (peut être null si pas loggé)
      final currentAdminId = fa.FirebaseAuth.instance.currentUser?.uid;

      // On part du toMap() du modèle
      final userData = user.toMap();

      // Si createdAt/updatedAt pas remplis dans le modèle → on force serverTimestamp
      userData['createdAt'] ??= FieldValue.serverTimestamp();
      userData['updatedAt'] = FieldValue.serverTimestamp();

      // ✅ très important : marquer qui a créé cet utilisateur
      userData['createdBy'] = currentAdminId;

      // Si les heures de travail ne sont pas spécifiées, utiliser 8h-17h
      if (userData['startWorkTime'] == null ||
          userData['startWorkTime'].toString().isEmpty) {
        final defaultSchedule = getDefaultWorkSchedule();
        userData['startWorkTime'] = defaultSchedule['startWorkTime'];
        userData['endWorkTime'] = defaultSchedule['endWorkTime'];
        userData['dailyWorkHours'] = defaultSchedule['dailyWorkHours'];
      }

      await ref.set(userData);

      _log(
        '✅ Utilisateur créé avec horaires: ${userData['startWorkTime']} - '
            '${userData['endWorkTime']} (${userData['dailyWorkHours']}h/jour) '
            'et createdBy=$currentAdminId',
      );
    } catch (e) {
      _log('❌ Erreur création utilisateur: $e');
      throw Exception('Erreur création utilisateur: $e');
    }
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
    double? hours, // Heures saisies par l'admin pour CE déplacement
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

      // 👇 Appliquer la logique de limitation des heures
      double hoursToSave = hours ?? _asDouble(userData['dailyWorkHours']) ?? 0.0;

      // Limiter à 8h si les heures dépassent 8h
      if (hoursToSave > 8.0) {
        hoursToSave = 8.0; // Limite à 8 heures
      }

      final actionDescription = _getActionDescription(
        action,
        userName,
        currentCityName,
        newCityName,
      );

      final batch = _db.batch();

      // 🔁 Mise à jour de l'utilisateur
      batch.update(userDoc, {
        'cityId': newCityId ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
        // dailyWorkHours reste une config de base, on ne la modifie pas forcément ici
      });

      // 📝 Historique d’affectation AVEC les heures saisies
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
        'hours': hoursToSave, // 🔹 Heures ajustées ici
        'changedAt': FieldValue.serverTimestamp(),
        'timestamp': FieldValue.serverTimestamp(),
        'action': action,
        'actionDescription': actionDescription,
      });

      await batch.commit();
      _log('✅ Historique mis à jour pour $userName: $actionDescription (hours=$hoursToSave)');
    } catch (e) {
      _log('❌ Erreur mise à jour ville avec historique: $e');
      throw Exception('Erreur mise à jour ville avec historique: $e');
    }
  }



  Future<List<Map<String, dynamic>>> getFormattedHistoryForExport() async {
    try {
      final snapshot = await _db
          .collection('user_city_history')
          .orderBy('changedAt', descending: true)
          .limit(1000)
          .get();

      print("📊 Documents trouvés dans user_city_history: ${snapshot.docs.length}");

      final List<Map<String, dynamic>> result = [];

      for (final doc in snapshot.docs) {
        final data = doc.data();

        // DÉBOGAGE DÉTAILLÉ
        print("🔍 Document ID: ${doc.id}");
        print("   - changedAt: ${data['changedAt']}");
        print("   - timestamp: ${data['timestamp']}");
        print("   - newCityName: ${data['newCityName']}");
        print("   - previousCityName: ${data['previousCityName']}");
        print("   - userName: ${data['userName']}");
        print("   - userId: ${data['userId']}");
        print("   - action: ${data['action']}");
        print("   - Toutes les clés: ${data.keys.toList()}");

        // Récupération robuste de la date
        dynamic dateValue = data['changedAt'] ?? data['timestamp'];
        if (dateValue == null) {
          print("⚠️ Aucune date trouvée pour ce document");
          continue;
        }

        // Récupération robuste du nom de ville
        String cityName = data['newCityName'] ?? data['previousCityName'] ?? '';
        if (cityName.isEmpty) {
          print("⚠️ Aucun nom de ville trouvé pour ce document");
        }

        // Récupération robuste du nom d'utilisateur
        String userName = data['userName'] ?? '';
        if (userName.isEmpty) {
          print("⚠️ Aucun nom d'utilisateur trouvé pour ce document");
        }

        // Récupération robuste des heures
        final double hours =
            _asDouble(data['hours'] ?? data['dailyWorkHours']) ?? 0.0;

        final formattedEntry = {
          "date": dateValue,
          "city": cityName,
          "userName": userName,
          "userId": data['userId'] ?? '',
          "action": data['action'] ?? '',
          "changedBy": data['changedBy'] ?? '',
          "hours": hours, // 🔹 ajout ici
        };

        result.add(formattedEntry);
        print("✅ Entrée formatée: $formattedEntry");
      }

      print("🎯 Total des entrées formatées: ${result.length}");
      return result;
    } catch (e) {
      print('❌ ERREUR CRITIQUE dans getFormattedHistoryForExport: $e');
      return [];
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

  // ===== CONFIGURATION PAR DÉFAUT DES HEURES DE TRAVAIL =====

  /// Retourne la configuration par défaut des heures de travail (8h-17h)
  Map<String, dynamic> getDefaultWorkSchedule() {
    final start = '${_workDayStart.hour.toString().padLeft(2, '0')}:${_workDayStart.minute.toString().padLeft(2, '0')}';
    final end = '${_workDayEnd.hour.toString().padLeft(2, '0')}:${_workDayEnd.minute.toString().padLeft(2, '0')}';

    return {
      'startWorkTime': start,
      'endWorkTime': end,
      'dailyWorkHours': _defaultDailyHours,
    };
  }

  // ===== MÉTHODE POUR OBTENIR LA PLAGE DE TRAVAIL =====

  (TimeOfDay, TimeOfDay) getWorkTimeRange() {
    return (_workDayStart, _workDayEnd);
  }

  // ===== MÉTHODE POUR VÉRIFIER SI UNE HEURE EST DANS LA PLAGE DE TRAVAIL =====

  bool isDuringWorkHours(DateTime dateTime) {
    final hour = dateTime.hour;
    final minute = dateTime.minute;

    final startTotalMinutes = _workDayStart.hour * 60 + _workDayStart.minute;
    final endTotalMinutes = _workDayEnd.hour * 60 + _workDayEnd.minute;
    final currentTotalMinutes = hour * 60 + minute;

    return currentTotalMinutes >= startTotalMinutes && currentTotalMinutes <= endTotalMinutes;
  }

  // ===== MÉTHODES UTILITAIRES =====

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
    // Garde la date lisible ; si tu veux l'heure, utilise HH:mm
    return '${dateTime.day.toString().padLeft(2, '0')}/'
        '${dateTime.month.toString().padLeft(2, '0')}/'
        '${dateTime.year}';
  }

  int _calculateWorkingDaysCount(DateTime startDate, DateTime endDate) {
    int count = 0;
    DateTime current = DateTime(startDate.year, startDate.month, startDate.day);
    final last = DateTime(endDate.year, endDate.month, endDate.day);

    while (current.isBefore(last) || current.isAtSameMomentAs(last)) {
      // Compter seulement les jours de semaine (lundi-vendredi)
      if (current.weekday >= DateTime.monday && current.weekday <= DateTime.friday) {
        count++;
      }
      current = current.add(const Duration(days: 1));
    }

    return count > 0 ? count : 1; // Au moins 1 jour pour éviter la division par zéro
  }
  /// 🔴 VERSION TEMPS RÉEL : résumé des heures depuis la collection workdays
  /// 🔴 VERSION TEMPS RÉEL : résumé des heures à partir de user_city_history
  Stream<Map<String, dynamic>> watchUserWorkHoursSummary(String userId) {
    return _db
        .collection('user_city_history')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((historySnapshot) {
      _log('🔁 [STREAM] user_city_history maj pour: $userId '
          '(count=${historySnapshot.docs.length})');

      double totalHours = 0.0;
      final days = <String>{};

      for (final doc in historySnapshot.docs) {
        final data = doc.data();
        final String? ymd =
        _asYmdString(data['changedAt'] ?? data['timestamp']);
        final double? rawHours = _asDouble(data['hours'] ?? data['dailyWorkHours']);

        _log('   [STREAM] 📅 $ymd: ${rawHours}h (déplacement)');

        if (ymd != null && rawHours != null && rawHours > 0) {
          totalHours += rawHours;
          days.add(ymd);
        }
      }

      _log('🎯 [STREAM] Résumé pour $userId: '
          '$totalHours heures sur ${days.length} jours (basé sur les déplacements)');

      return {
        'totalHours': totalHours,
        'daysCount': days.length,
      };
    });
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
  /// Calcule les heures/jour à partir de user_city_history.hours
  Future<Map<String, double>> _fetchDailyHoursFromHistory(
      String userId, double dailyWorkHoursThreshold) async {
    final daily = <String, double>{};

    try {
      final querySnapshot = await _db
          .collection('user_city_history')
          .where('userId', isEqualTo: userId)
          .orderBy('changedAt', descending: false)
          .limit(1000)
          .get();

      _log('📋 user_city_history trouvés: ${querySnapshot.docs.length}');

      int validCount = 0;
      int workedDaysCount = 0;
      int partialDaysCount = 0;

      for (final doc in querySnapshot.docs) {
        try {
          final data = doc.data();

          final String? ymd =
          _asYmdString(data['changedAt'] ?? data['timestamp']);
          final double? hours =
          _asDouble(data['hours'] ?? data['dailyWorkHours']);

          if (ymd != null && hours != null && hours > 0) {
            // On additionne toutes les heures de la même journée
            daily.update(ymd, (prev) => prev + hours, ifAbsent: () => hours);
            validCount++;

            if (daily[ymd]! >= dailyWorkHoursThreshold) {
              workedDaysCount++;
              _log('   ✅ $ymd: ${daily[ymd]}h → JOUR TRAVAILLÉ');
            } else {
              partialDaysCount++;
              _log('   ⚠️ $ymd: ${daily[ymd]}h → Jour partiel (seuil: ${dailyWorkHoursThreshold}h)');
            }
          }
        } catch (e) {
          _log('⚠️ Erreur parsing user_city_history ${doc.id}: $e');
        }
      }

      _log('📊 Récapitulatif (depuis user_city_history):');
      _log('   • Total valides: $validCount');
      _log('   • Jours travaillés: $workedDaysCount');
      _log('   • Jours partiels: $partialDaysCount');
    } catch (e) {
      _log('❌ Erreur récupération user_city_history: $e');
    }

    return daily;
  }

}