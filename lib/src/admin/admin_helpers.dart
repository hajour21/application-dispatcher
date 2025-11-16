import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/city.dart';


String getCityNameHelper(String? cityId, List<City> cities) {
  if (cityId == null || cityId.isEmpty) return 'Non affecté';
  try {
    return cities.firstWhere((c) => c.id == cityId).name;
  } catch (_) {
    return 'Ville inconnue';
  }
}


void showSnackHelper(BuildContext context, String message, {bool isError = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError ? Colors.red : Colors.green,
      duration: const Duration(seconds: 2),
    ),
  );
}


String formatTimestamp(Timestamp? ts) {
  if (ts == null) return 'Date inconnue';
  final d = ts.toDate();
  final m = d.minute.toString().padLeft(2, '0');
  final h = d.hour.toString().padLeft(2, '0');
  return '${d.day}/${d.month}/${d.year} à $h:$m';
}