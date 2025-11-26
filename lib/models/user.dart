// lib/models/user.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class User {
  final String id;
  final String name;
  final String email;
  final String? cityId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // Nouveaux champs pour les horaires de travail
  final TimeOfDay startWorkTime;
  final TimeOfDay endWorkTime;
  final double dailyWorkHours;
  final String? createdBy;
  const User({
    required this.id,
    required this.name,
    required this.email,
    this.cityId,
    this.createdAt,
    this.updatedAt,
    // Valeurs par défaut : 8h-17h (8 heures de travail)
    this.startWorkTime = const TimeOfDay(hour: 8, minute: 0),
    this.endWorkTime = const TimeOfDay(hour: 17, minute: 0),
    this.dailyWorkHours = 8.0,
    this.createdBy,
  });

  factory User.fromMap(String id, Map<String, dynamic> map) {
    // Parsing des horaires de travail
    TimeOfDay parseTimeOfDay(dynamic timeData) {
      if (timeData is String) {
        final parts = timeData.split(':');
        if (parts.length == 2) {
          return TimeOfDay(
            hour: int.parse(parts[0]),
            minute: int.parse(parts[1]),
          );
        }
      } else if (timeData is Map<String, dynamic>) {
        return TimeOfDay(
          hour: (timeData['hour'] as int?) ?? 8,
          minute: (timeData['minute'] as int?) ?? 0,
        );
      }
      return const TimeOfDay(hour: 8, minute: 0);
    }

    return User(
      id: id,
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      cityId: map['cityId'] as String?,
      createdAt: _parseTimestamp(map['createdAt']),
      updatedAt: _parseTimestamp(map['updatedAt']),
      startWorkTime: parseTimeOfDay(map['startWorkTime']),
      endWorkTime: parseTimeOfDay(map['endWorkTime']),
      dailyWorkHours: (map['dailyWorkHours'] as num?)?.toDouble() ?? 8.0,
      createdBy: map['createdBy'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'cityId': cityId ?? '',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'startWorkTime': '${startWorkTime.hour}:${startWorkTime.minute.toString().padLeft(2, '0')}',
      'endWorkTime': '${endWorkTime.hour}:${endWorkTime.minute.toString().padLeft(2, '0')}',
      'dailyWorkHours': dailyWorkHours,
      'createdBy': createdBy,
    };
  }

  User copyWith({
    String? name,
    String? email,
    String? cityId,
    TimeOfDay? startWorkTime,
    TimeOfDay? endWorkTime,
    double? dailyWorkHours,
    String? createdBy,
  }) {
    return User(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      cityId: cityId ?? this.cityId,
      createdAt: createdAt,
      updatedAt: updatedAt,
      startWorkTime: startWorkTime ?? this.startWorkTime,
      endWorkTime: endWorkTime ?? this.endWorkTime,
      dailyWorkHours: dailyWorkHours ?? this.dailyWorkHours,
      createdBy: createdBy ?? this.createdBy,
    );
  }

  static DateTime? _parseTimestamp(dynamic timestamp) {
    if (timestamp == null) return null;
    if (timestamp is Timestamp) return timestamp.toDate();
    if (timestamp is DateTime) return timestamp;
    if (timestamp is String) return DateTime.tryParse(timestamp);
    return null;
  }

  // Méthode utilitaire pour formater l'heure (pour les logs)
  String formatTimeOfDay(TimeOfDay time) {
    return '${time.hour}:${time.minute.toString().padLeft(2, '0')}';
  }

  @override
  String toString() {
    return 'User(id: $id, name: $name, workTime: ${formatTimeOfDay(startWorkTime)}-${formatTimeOfDay(endWorkTime)} ($dailyWorkHours/jour)';
  }
}