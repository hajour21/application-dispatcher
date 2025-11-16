// lib/src/services/notification_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class NotificationService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String notificationsCollection = 'notifications';
  static const String usersCollection = 'users';

  // --- ENVOI : affectation de ville ---
  Future<void> sendAssignmentNotification({
    required String userId,
    required String userName,
    required String cityName,
    required String previousCity,
    required bool isNewAssignment,
  }) async {
    try {
      final adminName = _auth.currentUser?.displayName ?? 'Administrateur';
      final title = isNewAssignment ? '🎯 Nouvelle affectation' : '🔄 Changement de ville';
      final body  = isNewAssignment
          ? 'Vous avez été assigné à la ville de $cityName'
          : 'Votre ville a changé: $previousCity → $cityName';

      await _db.collection(notificationsCollection).add({
        'userId': userId,
        'userName': userName,
        'title': title,
        'body': body,
        'type': 'city_assignment',
        'cityName': cityName,
        'previousCity': previousCity,
        'isNewAssignment': isNewAssignment,
        'adminName': adminName,
        // Double timestamp : serveur (peut être null qq ms) + client immédiat
        'timestamp': FieldValue.serverTimestamp(),
        'timestampClient': Timestamp.now(),
        'read': false,
        'icon': isNewAssignment ? '🎯' : '🔄',
      });
    } catch (e) {
      throw Exception('Erreur envoi notification: $e');
    }
  }

  // --- ENVOI : notification générique ---
  Future<void> sendGeneralNotification({
    required String title,
    required String body,
    required String type,
    String? targetUserId,
    String? cityId,
  }) async {
    try {
      final senderName = _auth.currentUser?.displayName ?? 'Administrateur';
      final base = <String, dynamic>{
        'title': title,
        'body': body,
        'type': type,
        'senderName': senderName,
        'timestamp': FieldValue.serverTimestamp(), // peut être null immédiatement
        'timestampClient': Timestamp.now(),        // fallback immédiat
        'read': false,
        'icon': _iconForType(type),
      };

      if (targetUserId != null) {
        await _db.collection(notificationsCollection).add({
          ...base,
          'userId': targetUserId,
        });
        return;
      }

      if (cityId != null) {
        final users = await _getUsersByCity(cityId);
        for (final u in users) {
          await _db.collection(notificationsCollection).add({
            ...base,
            'userId': u['id'],
            'userName': u['name'],
          });
        }
        return;
      }

      final users = await _getAllUsers();
      for (final u in users) {
        await _db.collection(notificationsCollection).add({
          ...base,
          'userId': u['id'],
          'userName': u['name'],
        });
      }
    } catch (e) {
      throw Exception('Erreur envoi notification générale: $e');
    }
  }

  // --- LECTURE : stream notifications d’un user ---
  // Pas d'orderBy Firestore => pas d’index composite requis.
  // On trie localement sur (timestamp || timestampClient) desc.
  Stream<List<Map<String, dynamic>>> getUserNotifications(String userId) {
    if (userId.isEmpty) return const Stream.empty();

    return _db
        .collection(notificationsCollection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((s) {
      final items = s.docs.map((d) {
        final data = d.data();
        final tsServer = data['timestamp'] as Timestamp?;
        final tsClient = data['timestampClient'] as Timestamp?;
        final bestTs = tsServer ?? tsClient;
        return {
          'id': d.id,
          ...data,
          'bestTimestamp': bestTs,
          'formattedTime': _formatTimestamp(bestTs),
        };
      }).toList();

      items.sort((a, b) {
        final ta = a['bestTimestamp'] as Timestamp?;
        final tb = b['bestTimestamp'] as Timestamp?;
        if (ta == null && tb == null) return 0;
        if (ta == null) return 1;
        if (tb == null) return -1;
        return tb.compareTo(ta);
      });

      return items;
    });
  }

  // --- LECTURE : compteur non-lues ---
  Stream<int> getUnreadNotificationsCount(String userId) {
    if (userId.isEmpty) return const Stream.empty();
    return _db
        .collection(notificationsCollection)
        .where('userId', isEqualTo: userId)
        .where('read', isEqualTo: false)
        .snapshots()
        .map((s) => s.size);
  }

  // --- ACTIONS ---
  Future<void> markAsRead(String notificationId) async {
    if (notificationId.isEmpty) return;
    await _db.collection(notificationsCollection).doc(notificationId).update({
      'read': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markAllAsRead(String userId) async {
    final q = await _db
        .collection(notificationsCollection)
        .where('userId', isEqualTo: userId)
        .where('read', isEqualTo: false)
        .get();

    final batch = _db.batch();
    for (final d in q.docs) {
      batch.update(d.reference, {
        'read': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<void> deleteNotification(String notificationId) async {
    if (notificationId.isEmpty) return;
    await _db.collection(notificationsCollection).doc(notificationId).delete();
  }

  Future<void> deleteAllUserNotifications(String userId) async {
    final q = await _db
        .collection(notificationsCollection)
        .where('userId', isEqualTo: userId)
        .get();
    final batch = _db.batch();
    for (final d in q.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }

  // --- STATS ---
  Future<Map<String, int>> getNotificationStats(String userId) async {
    try {
      final total = await _db
          .collection(notificationsCollection)
          .where('userId', isEqualTo: userId)
          .get();
      final unread = await _db
          .collection(notificationsCollection)
          .where('userId', isEqualTo: userId)
          .where('read', isEqualTo: false)
          .get();
      return {
        'total': total.docs.length,
        'unread': unread.docs.length,
        'read': total.docs.length - unread.docs.length,
      };
    } catch (_) {
      return {'total': 0, 'unread': 0, 'read': 0};
    }
  }

  // ----------------- PRIVÉ -----------------

  Future<List<Map<String, dynamic>>> _getAllUsers() async {
    final s = await _db
        .collection(usersCollection)
        .where('role', isEqualTo: 'user')
        .get();
    return s.docs.map((d) => {'id': d.id, ...d.data()}).toList();
  }

  Future<List<Map<String, dynamic>>> _getUsersByCity(String cityId) async {
    final s = await _db
        .collection(usersCollection)
        .where('cityId', isEqualTo: cityId)
        .get();
    return s.docs.map((d) => {'id': d.id, ...d.data()}).toList();
  }

  String _formatTimestamp(Timestamp? ts) {
    if (ts == null) return 'Date inconnue';
    final dt = ts.toDate();
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'À l’instant';
    if (diff.inMinutes < 60) return 'Il y a ${diff.inMinutes} min';
    if (diff.inHours   < 24) return 'Il y a ${diff.inHours} h';
    if (diff.inDays    < 7)  return 'Il y a ${diff.inDays} j';
    return DateFormat('dd/MM/yyyy à HH:mm').format(dt);
  }

  String _iconForType(String type) {
    switch (type) {
      case 'city_assignment': return '🎯';
      case 'welcome':        return '👋';
      case 'city_update':    return '🏙️';
      case 'system':         return '⚙️';
      case 'alert':          return '🚨';
      case 'info':           return 'ℹ️';
      default:               return '📢';
    }
  }
}
