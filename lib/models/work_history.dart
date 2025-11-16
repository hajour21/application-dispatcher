// lib/models/work_history.dart
class UserWorkHistory {
  final Map<String, double> daily;
  final double totalHours;
  final List<AssignmentItem> assignments;
  final List<AssignmentGap> gaps;
  final int workedDays; // Nouveau: nombre de jours travaillés
  final double dailyWorkHoursThreshold; // Nouveau: seuil personnalisé

  const UserWorkHistory({
    required this.daily,
    required this.totalHours,
    required this.assignments,
    required this.gaps,
    this.workedDays = 0,
    this.dailyWorkHoursThreshold = 8.0,
  });

  factory UserWorkHistory.empty() {
    return UserWorkHistory(
      daily: {},
      totalHours: 0.0,
      assignments: [],
      gaps: [],
      workedDays: 0,
      dailyWorkHoursThreshold: 8.0,
    );
  }

  // Calculer le taux de présence
  double get presenceRate {
    if (daily.isEmpty) return 0.0;
    return (workedDays / daily.length) * 100;
  }

  // Calculer la moyenne d'heures par jour travaillé
  double get averageHoursPerWorkedDay {
    if (workedDays == 0) return 0.0;
    return totalHours / workedDays;
  }

  // Nombre de jours partiels (avec activité mais pas assez d'heures)
  int get partialDays {
    return daily.length - workedDays;
  }
}

class AssignmentItem {
  final String cityId;
  final String cityName;
  final DateTime startAt;
  final DateTime? endAt;

  const AssignmentItem({
    required this.cityId,
    required this.cityName,
    required this.startAt,
    this.endAt,
  });
}

class AssignmentGap {
  final String fromCity;
  final String toCity;
  final DateTime fromDate;
  final DateTime toDate;
  final double hours;

  const AssignmentGap({
    required this.fromCity,
    required this.toCity,
    required this.fromDate,
    required this.toDate,
    required this.hours,
  });
}