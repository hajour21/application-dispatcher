import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math' as math;

class ExportPage extends StatefulWidget {
  final List<String> cities;
  final List<Map<String, dynamic>> users;
  final List<Map<String, dynamic>> history;

  const ExportPage({
    super.key,
    required this.cities,
    required this.users,
    required this.history,
  });

  @override
  State<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends State<ExportPage> {
  DateTimeRange? selectedRange;
  DateTime? selectedDay;
  String searchQuery = "";
  bool isSingleDay = false;
  bool _isExporting = false;

  /// PICK SINGLE DAY
  Future<void> pickSingleDay() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        selectedDay = picked;
        selectedRange = null;
      });
    }
  }

  /// PICK DATE RANGE
  Future<void> pickDateRange() async {
    DateTime now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: now,
      initialDateRange: DateTimeRange(
        start: now.subtract(const Duration(days: 7)),
        end: now,
      ),
    );
    if (range != null) {
      setState(() {
        selectedRange = range;
        selectedDay = null;
      });
    }
  }

  /// CALCULER LE TOTAL DES HEURES (max 8h par entrée)
  double get totalHours {
    double total = 0.0;

    for (final entry in filteredData) {
      final raw = entry["hours"];
      double hours = 0.0;

      if (raw is int) {
        hours = raw.toDouble();
      } else if (raw is double) {
        hours = raw;
      } else if (raw is String) {
        hours = double.tryParse(raw) ?? 0.0;
      }

      // ✅ Ne jamais dépasser 8h par entrée
      hours = math.min(hours, 8.0);

      total += hours;
    }

    return total;
  }
  /// TOTAL HEURES PAR JOUR (en se basant sur filteredData)
  Map<String, double> get dailyTotals {
    final map = <String, double>{};

    for (final entry in filteredData) {
      final dynamic dateValue = entry["date"];
      DateTime d;

      // Normaliser la date
      if (dateValue is Timestamp) {
        d = dateValue.toDate();
      } else if (dateValue is DateTime) {
        d = dateValue;
      } else if (dateValue is String) {
        try {
          d = DateTime.parse(dateValue);
        } catch (_) {
          continue;
        }
      } else {
        continue;
      }

      // clé YYYY-MM-DD
      final ymd =
          "${d.year.toString().padLeft(4, '0')}-"
          "${d.month.toString().padLeft(2, '0')}-"
          "${d.day.toString().padLeft(2, '0')}";

      // Récup des heures (comme pour totalHours)
      final raw = entry["hours"];
      double hours = 0.0;

      if (raw is int) {
        hours = raw.toDouble();
      } else if (raw is double) {
        hours = raw;
      } else if (raw is String) {
        hours = double.tryParse(raw) ?? 0.0;
      }

      // Ne jamais dépasser 8h par entrée
      hours = math.min(hours, 8.0);

      // On additionne les heures de la même journée
      map.update(ymd, (prev) => prev + hours, ifAbsent: () => hours);
    }

    return map;
  }

  /// FILTER DATA
  List<Map<String, dynamic>> get filteredData {
    List<Map<String, dynamic>> list = widget.history;

    // Filtre date : jour unique
    if (selectedDay != null) {
      list = list.where((item) {
        final dynamic dateValue = item["date"];
        DateTime d;

        if (dateValue is Timestamp) {
          d = dateValue.toDate();
        } else if (dateValue is DateTime) {
          d = dateValue;
        } else if (dateValue is String) {
          d = DateTime.parse(dateValue);
        } else {
          return false;
        }

        return d.year == selectedDay!.year &&
            d.month == selectedDay!.month &&
            d.day == selectedDay!.day;
      }).toList();
    }
    // Filtre date : période
    else if (selectedRange != null) {
      list = list.where((item) {
        final dynamic dateValue = item["date"];
        DateTime d;

        if (dateValue is Timestamp) {
          d = dateValue.toDate();
        } else if (dateValue is DateTime) {
          d = dateValue;
        } else if (dateValue is String) {
          d = DateTime.parse(dateValue);
        } else {
          return false;
        }

        return !d.isBefore(selectedRange!.start) &&
            !d.isAfter(selectedRange!.end);
      }).toList();
    }

    // Filtre texte : ville ou utilisateur
    if (searchQuery.isNotEmpty) {
      list = list.where((e) {
        return e["city"]?.toString().toLowerCase().contains(searchQuery) == true ||
            e["userName"]?.toString().toLowerCase().contains(searchQuery) == true;
      }).toList();
    }

    return list;
  }

  /// GÉNÉRER LE NOM DU FICHIER
  String getFileName() {
    String datePart = "";

    if (selectedDay != null) {
      datePart =
      "_${selectedDay!.day.toString().padLeft(2, '0')}-${selectedDay!.month.toString().padLeft(2, '0')}-${selectedDay!.year}";
    } else if (selectedRange != null) {
      datePart =
      "_${selectedRange!.start.day.toString().padLeft(2, '0')}-${selectedRange!.start.month.toString().padLeft(2, '0')}-${selectedRange!.start.year}_au_${selectedRange!.end.day.toString().padLeft(2, '0')}-${selectedRange!.end.month.toString().padLeft(2, '0')}-${selectedRange!.end.year}";
    } else {
      final now = DateTime.now();
      datePart =
      "_${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}";
    }

    return "historique_des_villes$datePart.csv";
  }

  /// TROUVER LE DOSSIER TEMPORAIRE
  Future<Directory> _getTempDirectory() async {
    try {
      Directory tempDir = await getTemporaryDirectory();
      final exportDir = Directory('${tempDir.path}/exports');
      if (!await exportDir.exists()) {
        await exportDir.create(recursive: true);
      }
      return exportDir;
    } catch (e) {
      print("❌ Erreur dossier temporaire: $e");
      rethrow;
    }
  }

  /// EXPORT CSV - VERSION COMPLÈTE (Date;Jour;Projet;Employé;Heures)
  Future<File> exportCSV() async {
    if (filteredData.isEmpty) {
      throw Exception("Aucune donnée à exporter");
    }

    final buffer = StringBuffer();
    // Ajouter BOM UTF-8 pour Excel
    buffer.write('\uFEFF');
    buffer.writeln("Date;Jour;Projet;Employé;Heures");

    // Jours de la semaine en français
    const weekdays = [
      "Lundi",
      "Mardi",
      "Mercredi",
      "Jeudi",
      "Vendredi",
      "Samedi",
      "Dimanche",
    ];

    for (final entry in filteredData) {
      final dynamic dateValue = entry["date"];
      DateTime d;

      // 🔹 Normaliser la date
      if (dateValue is Timestamp) {
        d = dateValue.toDate();
      } else if (dateValue is DateTime) {
        d = dateValue;
      } else if (dateValue is String) {
        try {
          d = DateTime.parse(dateValue);
        } catch (_) {
          // Format inconnu → on ignore cette ligne
          continue;
        }
      } else {
        // Type de date non géré → on saute
        continue;
      }

      // 📅 Date JJ/MM/AAAA
      final dateString =
          "${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}";

      // 🗓 Jour de la semaine (1 = Lundi, ..., 7 = Dimanche)
      final dayName = weekdays[d.weekday - 1];

      // 🏗 Nom du projet (city dans l'historique)
      final project = _cleanCSVValue(entry["city"]?.toString() ?? "Inconnu");

      // 👷 Nom de l'employé
      final employee = _cleanCSVValue(entry["userName"]?.toString() ?? "Inconnu");

      // ⏱ Heures travaillées
      final rawHours = entry["hours"];
      double hours = 0.0;

      if (rawHours is int) {
        hours = rawHours.toDouble();
      } else if (rawHours is double) {
        hours = rawHours;
      } else if (rawHours is String) {
        hours = double.tryParse(rawHours) ?? 0.0;
      }

      // ✅ Ne jamais dépasser 8h par entrée
      hours = math.min(hours, 8.0);

      // 📝 Écriture de la ligne CSV
      buffer.writeln(
        "$dateString;$dayName;$project;$employee;${hours.toStringAsFixed(2)}",
      );
    }

    final tempDir = await _getTempDirectory();
    final fileName = getFileName();
    final file = File('${tempDir.path}/$fileName');

    try {
      final savedFile = await file.writeAsString(buffer.toString(), encoding: utf8);

      if (await savedFile.exists()) {
        return savedFile;
      } else {
        throw Exception("Le fichier n'a pas été créé");
      }
    } catch (e) {
      print("❌ Erreur écriture fichier: $e");
      rethrow;
    }
  }

  /// NETTOYER LES VALEURS POUR CSV
  String _cleanCSVValue(String value) {
    return value
        .replaceAll(';', ',')
        .replaceAll('\n', ' ')
        .replaceAll('\r', ' ')
        .replaceAll('"', "'");
  }

  /// TÉLÉCHARGER ET PARTAGER DIRECTEMENT
  Future<void> downloadAndShare() async {
    if (_isExporting) return;

    setState(() {
      _isExporting = true;
    });

    try {
      if (filteredData.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("❌ Aucune donnée à exporter"),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      // Afficher un indicateur de progression
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1A237E)),
                ),
                const SizedBox(height: 16),
                const Text(
                  "Génération du fichier...",
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "${filteredData.length} entrées (${totalHours.toStringAsFixed(2)}h)",
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          );
        },
      );

      // Créer le fichier CSV
      final file = await exportCSV();

      // Fermer le dialog de progression
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }

      // VÉRIFICATION FINALE
      final fileExists = await file.exists();
      final fileSize = await file.length();

      if (fileExists && fileSize > 0) {
        // PARTAGER DIRECTEMENT LE FICHIER
        await _shareFile(file);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("✅ Fichier prêt au partage (${totalHours.toStringAsFixed(2)}h)"),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        throw Exception("Fichier créé mais vide");
      }
    } catch (e) {
      // Fermer le dialog de progression en cas d'erreur
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }

      print("❌ ERREUR: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("❌ Erreur: ${e.toString()}"),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      setState(() {
        _isExporting = false;
      });
    }
  }

  /// PARTAGER LE FICHIER
  Future<void> _shareFile(File file) async {
    try {
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'text/csv')],
        subject: 'Historique des Villes',
        text:
        'Fichier exporté: ${getFileName()}\n${filteredData.length} entrées exportées (${totalHours.toStringAsFixed(2)} heures)',
      );
    } catch (e) {
      print("❌ Erreur partage: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Erreur lors du partage: ${e.toString()}"),
          backgroundColor: Colors.orange,
        ),
      );
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Exporter les données"),
        backgroundColor: const Color(0xFF1A237E),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // RECHERCHE
            TextField(
              decoration: InputDecoration(
                hintText: "Rechercher ville ou utilisateur…",
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              onChanged: (v) => setState(() => searchQuery = v.toLowerCase()),
            ),
            const SizedBox(height: 16),

            // CHOIX TYPE DE FILTRE DATE
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Text("Jour unique"),
                    selected: isSingleDay,
                    onSelected: (selected) {
                      setState(() {
                        isSingleDay = selected;
                        if (!selected) {
                          selectedDay = null;
                        }
                      });
                    },
                    selectedColor: const Color(0xFF1A237E),
                    labelStyle: TextStyle(
                      color: isSingleDay ? Colors.white : Colors.grey.shade700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Text("Période"),
                    selected: !isSingleDay,
                    onSelected: (selected) {
                      setState(() {
                        isSingleDay = !selected;
                        if (!selected) {
                          selectedRange = null;
                        }
                      });
                    },
                    selectedColor: const Color(0xFF1A237E),
                    labelStyle: TextStyle(
                      color: !isSingleDay ? Colors.white : Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // BOUTON DATE SELON LE CHOIX
            if (isSingleDay)
              ElevatedButton.icon(
                onPressed: pickSingleDay,
                icon: const Icon(Icons.calendar_today),
                label: Text(
                  selectedDay == null
                      ? "Choisir un jour"
                      : "${selectedDay!.day.toString().padLeft(2, '0')}/${selectedDay!.month.toString().padLeft(2, '0')}/${selectedDay!.year}",
                ),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  backgroundColor: Colors.blue.shade50,
                  foregroundColor: const Color(0xFF1A237E),
                  elevation: 0,
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: pickDateRange,
                icon: const Icon(Icons.date_range),
                label: Text(
                  selectedRange == null
                      ? "Choisir une période"
                      : "${selectedRange!.start.day.toString().padLeft(2, '0')}/${selectedRange!.start.month.toString().padLeft(2, '0')}/${selectedRange!.start.year} → ${selectedRange!.end.day.toString().padLeft(2, '0')}/${selectedRange!.end.month.toString().padLeft(2, '0')}/${selectedRange!.end.year}",
                ),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  backgroundColor: Colors.blue.shade50,
                  foregroundColor: const Color(0xFF1A237E),
                  elevation: 0,
                ),
              ),
            const SizedBox(height: 20),

            // BOUTON EXPORT PRINCIPAL
            Column(
              children: [
                ElevatedButton.icon(
                  onPressed: (_isExporting || filteredData.isEmpty)
                      ? null
                      : downloadAndShare,
                  icon: _isExporting
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.file_download),
                  label: _isExporting
                      ? const Text("Génération en cours...")
                      : const Text("Générer et Partager le Fichier"),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 55),
                    backgroundColor: const Color(0xFF1A237E),
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Le fichier CSV sera généré et proposé au partage",
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),

            // INFO NOM DU FICHIER
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  const Text(
                    "📄 Fichier à générer:",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    getFileName(),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.blue,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "📊 ${filteredData.length} entrées à exporter",
                    style: TextStyle(
                      fontSize: 12,
                      color: filteredData.isEmpty ? Colors.grey : Colors.green,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: totalHours > 0 ? Colors.green.shade50 : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: totalHours > 0 ? Colors.green.shade200 : Colors.grey.shade300,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 16,
                          color: totalHours > 0 ? Colors.green : Colors.grey,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          "Total: ${totalHours.toStringAsFixed(2)}h",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: totalHours > 0 ? Colors.green.shade800 : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (filteredData.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      "Le fichier s'ouvrira dans l'application de partage",
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                        fontStyle: FontStyle.italic,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}