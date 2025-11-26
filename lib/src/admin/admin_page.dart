// lib/src/admin/admin_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fa;
// depuis Admin vers Manager
import '../manager/tabs/all_users_list.dart';
import '../manager/shared/ui_helpers.dart'; // si openSheet est ici
import '../manager/tabs/global_city_history_list.dart';

import '../../models/city.dart';
import '../../models/user.dart';

// Sub-modules
import '../services/firestore_service.dart';
import '../services/notification_service.dart';

import 'admin_users_section.dart';
import 'admin_city_grid.dart';
import 'admin_dialogs.dart';
import 'admin_history_panel.dart';
import 'admin_helpers.dart';
import 'csv_export_page.dart';
// ✅ IMPORT CityUsersSheet
import '../manager/bottom_sheets/cituuserbottomsheet.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  // Services
  final FirestoreService _service = FirestoreService();
  final NotificationService _notif = NotificationService();

  // State
  List<User> _users = [];
  List<City> _cities = [];

  // === NOUVELLE MÉTHODE : Popup de sélection des heures ===
  /// Popup pour saisir les heures à ajouter pour un user
  /// -> fonctionne aussi pour la toute première affectation
  Future<double?> _showHoursPopup({
    required String userId,
    required String userName,
  }) {
    final controller = TextEditingController();
    double? enteredHours;

    return showDialog<double>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                'Heures pour $userName',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              content: StreamBuilder<Map<String, dynamic>>(
                stream: _service.watchUserWorkHoursSummary(userId),
                builder: (context, snapshot) {
                  final data = snapshot.data;

                  // total actuel (toutes les affectations déjà enregistrées)
                  final rawTotal = data != null ? data['totalHours'] : 0;
                  final double currentTotal =
                  (rawTotal is num) ? rawTotal.toDouble() : 0.0;

                  final double? newTotal = enteredHours != null
                      ? currentTotal + enteredHours!
                      : null;

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total actuel : ${currentTotal.toStringAsFixed(1)} h',
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: controller,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Heures pour ce déplacement',
                          hintText: 'ex : 4.0 ou 7.5',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (value) {
                          setState(() {
                            enteredHours = double.tryParse(
                              value.replaceAll(',', '.'),
                            );
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                      if (newTotal != null)
                        Text(
                          'Total après ajout : ${newTotal.toStringAsFixed(1)} h',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  );
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(null),
                  child: const Text('Annuler'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final val = double.tryParse(
                      controller.text.replaceAll(',', '.'),
                    );
                    Navigator.of(ctx).pop(val);
                  },
                  child: const Text('Valider'),
                ),
              ],
            );
          },
        );
      },
    );
  }


  // === Core: assign + notify ===
  // === Core: assign + notify ===
  Future<void> _assignUserToCityAndNotify(String userId, String? cityId) async {
    // 1) retrouver le user pour avoir son nom
    final user = _users.firstWhere((u) => u.id == userId);

    // 2) ouvrir le popup POUR TOUTES LES AFFECTATIONS (même la première)
    final double? hours = await _showHoursPopup(
      userId: userId,
      userName: user.name,
    );

    // si l’admin annule → on fait rien
    if (hours == null) return;

    // 3) uid de l’admin qui fait l’action
    final currentAdminId =
        fa.FirebaseAuth.instance.currentUser?.uid ?? 'unknown';

    // 4) on envoie TOUT LE TEMPS les heures au service
    await _service.updateUserCityWithHistory(
      userId: userId,
      newCityId: cityId,
      changedBy: currentAdminId,
      hours: hours, // 👈 même 1ʳᵉ affectation
    );

    // (optionnel) snackbar / notification
  }



  // === Méthode pour supprimer un utilisateur ===
  Future<void> _deleteUser(String userId) async {
    try {
      await _service.deleteUser(userId);
      if (context.mounted) {
        showSnackHelper(context, '✅ Utilisateur supprimé');
      }
    } catch (e) {
      if (context.mounted) {
        showSnackHelper(context, 'Erreur lors de la suppression: $e', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = fa.FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF1A237E), // Bleu marine foncé
              Color(0xFF0D47A1), // Bleu profond
              Color(0xFF01579B), // Bleu clair
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header moderne avec actions
              _buildModernAppBar(context, uid),

              // Contenu principal
              Expanded(
                child: StreamBuilder<List<User>>(
                  stream: _service.streamUsers(),
                  builder: (context, usersSnap) {
                    if (usersSnap.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      );
                    }
                    _users = usersSnap.data ?? [];

                    return StreamBuilder<List<City>>(
                      stream: _service.streamCities(),
                      builder: (context, citiesSnap) {
                        if (citiesSnap.connectionState == ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          );
                        }
                        _cities = citiesSnap.data ?? [];

                        return CustomScrollView(
                          slivers: [
                            // Statistics Cards
                            SliverToBoxAdapter(
                              child: _buildStatisticsSection(_users, _cities),
                            ),

                            // Users Section
                            SliverToBoxAdapter(
                              child: _buildUsersSection(),
                            ),

                            // Cities Grid
                            _cities.isEmpty
                                ? SliverFillRemaining(
                              child: Center(
                                child: _buildEmptyState(),
                              ),
                            )
                                : SliverPadding(
                              padding: const EdgeInsets.all(16),
                              sliver: SliverGrid(
                                gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  childAspectRatio: 1.0,
                                ),
                                delegate: SliverChildBuilderDelegate(
                                      (context, i) => _buildModernCityCard(i),
                                  childCount: _cities.length,
                                ),
                              ),
                            ),

                            // Bottom spacing
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 20),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // === Helper badge circulaire (counter) ===
  Widget _buildCounterBadge(String text) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: Colors.red,
        shape: BoxShape.circle,
      ),
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  // Modern App Bar avec gradient - VERSION OPTIMISÉE
  Widget _buildModernAppBar(BuildContext context, String? uid) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.admin_panel_settings_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Nabil sallem ',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(width: 10),

                        // Date à droite du panel
                        Text(
                          "📅 ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}",
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Gestion des projets & ouvriers',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.8),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Action buttons row - WRAPPABLE
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 6),

                // 📁 Export CSV
                _buildActionButton(
                  context: context,
                  icon: Icons.download_rounded,
                  label: 'Export CSV',
                  onTap: () {
                    // Préparer les données pour l'export
                    final citiesList = _cities.map((city) => city.name).toList();

                    // Utilisation des propriétés existantes de User
                    final usersList = _users
                        .map((user) => {
                      "id": user.id,
                      "name": user.name,
                      "email": user.email,
                    })
                        .toList();
                    print("🔄 Chargement de l'historique pour l'export...");

                    // Récupérer l'historique depuis Firestore
                    _service.getAllCityHistory().then((history) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ExportPage(
                            cities: citiesList,
                            users: usersList,
                            history: history,
                          ),
                        ),
                      );
                    }).catchError((error) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text("Erreur chargement historique: $error")),
                      );
                    });
                  },
                ),

                const SizedBox(width: 6),

                // ✅ BOUTON : Historique Global
                _buildActionButton(
                  context: context,
                  icon: Icons.history_toggle_off_rounded,
                  label: 'Hist. Global',
                  onTap: () => _showGlobalHistoryPanel(context),
                ),

                const SizedBox(width: 6),

                // Ajouter projet
                _buildActionButton(
                  context: context,
                  icon: Icons.add_location_alt_outlined,
                  label: 'projet',
                  onTap: () => showAddCityDialog(
                    context,
                    _service,
                        (String m, {bool isError = false}) =>
                        showSnackHelper(context, m, isError: isError),
                  ),
                ),

                const SizedBox(width: 6),

                // Ajouter ouvrier
                _buildActionButton(
                  context: context,
                  icon: Icons.person_add_rounded,
                  label: 'ouvrier +',
                  onTap: () => showAddUserDialog(
                    context,
                    _service,
                        (String m, {bool isError = false}) =>
                        showSnackHelper(context, m, isError: isError),
                  ),
                ),

                //const SizedBox(width: 6),

                // 🔁 Ancien FAB 1 : projets & ouvriers
                //_buildActionButton(
                  //context: context,
                  //icon: Icons.location_city_rounded,
                  //label: 'projets & ouvriers',
                  //onTap: () => showModalBottomSheet(
                    //context: context,
                    //isScrollControlled: true,
                    //backgroundColor: Colors.white,
                    //builder: (_) => const FractionallySizedBox(
                      //heightFactor: 0.9,
                      //child: CityUsersSheet(),
                    //),
                  //),
                //),

               // const SizedBox(width: 6),

                // 🔁 Ancien FAB 2 : liste ouvriers
                //_buildActionButton(
                  //context: context,
                  //icon: Icons.group,
                  //label: 'liste ouvriers',
                  //onTap: () => openSheet(context, const AllUsersList()),
                //),

                const SizedBox(width: 6),

                // Déconnexion
                _buildActionButton(
                  context: context,
                  icon: Icons.logout_rounded,
                  label: 'Déconnexion',
                  onTap: _logout,
                  color: Colors.red.withOpacity(0.2),
                  iconColor: Colors.red.shade300,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
    Color? iconColor,
    Widget? badge,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 75,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: color ?? Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, color: iconColor ?? Colors.white, size: 20),
                  if (badge != null)
                    Positioned(
                      right: -8,
                      top: -8,
                      child: badge,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Statistics Section
  // Statistics Section
  Widget _buildStatisticsSection(List<User> users, List<City> cities) {
    // uid de l'admin actuellement connecté
    final currentAdminId = fa.FirebaseAuth.instance.currentUser?.uid;

    // 🔹 Si pas d'admin connecté → aucun ouvrier compté
    final workerUsers = currentAdminId == null
        ? <User>[]
        : users.where((u) => u.createdBy == currentAdminId).toList();

    final assignedUsers =
        workerUsers.where((u) => u.cityId?.isNotEmpty ?? false).length;
    final unassignedUsers = workerUsers.length - assignedUsers;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // 🟦 Carte ouvriers cliquable → liste ouvriers
          Expanded(
            child: _buildStatCard(
              icon: Icons.people_rounded,
              title: 'ouvriers',
              value: '${workerUsers.length}',   // ✅ seulement ceux créés par l'admin
              subtitle: '$assignedUsers affectés',
              color: Colors.blue,
              onTap: () {
                openSheet(context, const AllUsersList());
              },
            ),
          ),
          const SizedBox(width: 12),

          // 🟩 Carte projets cliquable → projets & ouvriers
          Expanded(
            child: _buildStatCard(
              icon: Icons.location_city_rounded,
              title: 'projets',
              value: '${cities.length}',
              subtitle: 'Actives',
              color: Colors.green,
              onTap: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.white,
                  builder: (_) => const FractionallySizedBox(
                    heightFactor: 0.9,
                    child: CityUsersSheet(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 12),

          // Carte Non affectés (non cliquable)
          Expanded(
            child: _buildStatCard(
              icon: Icons.person_off_rounded,
              title: 'Non affectés',
              value: '$unassignedUsers',
              subtitle: 'En attente',
              color: Colors.orange,
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    VoidCallback? onTap, // 👈 optionnel
  }) {
    final content = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A237E),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );

    if (onTap == null) {
      // pas cliquable
      return content;
    }

    // cliquable avec effet ripple
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: content,
      ),
    );
  }

  // Users Section - MODIFIÉ avec onDeleteUser
  Widget _buildUsersSection() {
    // uid de l'admin connecté
    final currentAdminId = fa.FirebaseAuth.instance.currentUser?.uid;

    // On ne garde que les users créés par cet admin
    final workerUsers = currentAdminId == null
        ? _users
        : _users.where((u) => u.createdBy == currentAdminId).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: AdminUsersSection(
          users: workerUsers, // 👈 plus _users directement
          cities: _cities,
          onAssign: _assignUserToCityAndNotify,
          onShowHistory: () => showAdminHistoryPanel(context, _service),
          onDeleteUser: _deleteUser,
        ),
      ),
    );
  }


  // Modern City Card
  Widget _buildModernCityCard(int index) {
    return AdminCityGridItem(
      city: _cities[index],
      users: _users,
      onAssign: _assignUserToCityAndNotify,
      onDeleteCity: (c) async {
        final cityUsers = _users.where((u) => u.cityId == c.id).toList();
        for (final u in cityUsers) {
          await _assignUserToCityAndNotify(u.id, null);
        }
        await _service.deleteCity(c.id);
        // ignore: use_build_context_synchronously
        showSnackHelper(context, 'projet "${c.name}" supprimée');
      },
    );
  }

  // Empty State
  Widget _buildEmptyState() {
    return SingleChildScrollView(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1A237E).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.location_city_rounded,
                size: 56,
                color: Color(0xFF1A237E),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Aucune projet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A237E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Ajoutez votre première projet en cliquant sur le bouton "projet" ci-dessus',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // === Déconnexion avec confirmation - VERSION SIMPLIFIÉE ===
  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Colors.red),
            SizedBox(width: 12),
            Text('Déconnexion'),
          ],
        ),
        content: const Text('Êtes-vous sûr de vouloir vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Annuler', style: TextStyle(color: Colors.grey.shade600)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Déconnexion', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await fa.FirebaseAuth.instance.signOut();
      // HomeGate écoute authStateChanges et redirigera automatiquement
    } catch (e) {
      if (!context.mounted) return;
      showSnackHelper(context, 'Erreur lors de la déconnexion: $e', isError: true);
    }
  }

  // === ✅ MÉTHODE : Panneau Historique Global ===
  void _showGlobalHistoryPanel(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, controller) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(30),
              topRight: Radius.circular(30),
            ),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A237E).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.history_rounded,
                        color: Color(0xFF1A237E),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Historique Global des projets',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A237E),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 22),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Contenu
              const Expanded(
                child: GlobalCityHistoryList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}