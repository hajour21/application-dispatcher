// lib/src/admin/admin_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fa;
// depuis Admin vers Manager
import '../manager/tabs/all_users_list.dart';
import '../manager/shared/ui_helpers.dart'; // si openSheet est ici

import '../../models/city.dart';
import '../../models/user.dart';

// Sub-modules
import '../services/firestore_service.dart';
import '../services/notification_service.dart';

import 'admin_header.dart';
import 'admin_users_section.dart';
import 'admin_city_grid.dart';
import 'admin_dialogs.dart';
import 'admin_history_panel.dart';
import 'admin_helpers.dart';
// ✅ IMPORT AJOUTÉ
import '../manager/tabs/global_city_history_list.dart';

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

  // === Core: assign + notify ===
  Future<void> _assignUserToCityAndNotify(String userId, String? newCityId) async {
    try {
      final user = _users.firstWhere((u) => u.id == userId);
      final previousCityId = user.cityId ?? '';

      final prevName = previousCityId.isEmpty ? 'Aucune' : getCityNameHelper(previousCityId, _cities);
      final newName = (newCityId == null || newCityId.isEmpty)
          ? 'Aucune'
          : getCityNameHelper(newCityId, _cities);

      await _service.updateUserCityWithHistory(
        userId: userId,
        newCityId: newCityId,
        changedBy: fa.FirebaseAuth.instance.currentUser?.displayName ?? 'Administrateur',
      );

      final isNewAssignment = previousCityId.isEmpty && (newCityId?.isNotEmpty ?? false);
      final isChange = previousCityId.isNotEmpty && (newCityId?.isNotEmpty ?? false);
      final isRemoval = previousCityId.isNotEmpty && (newCityId == null || newCityId.isEmpty);

      if (isNewAssignment || isChange) {
        await _notif.sendAssignmentNotification(
          userId: userId,
          userName: user.name,
          cityName: newName,
          previousCity: prevName,
          isNewAssignment: isNewAssignment,
        );
      } else if (isRemoval) {
        await _notif.sendGeneralNotification(
          title: '🚫 Retrait de la ville',
          body: 'Vous avez été retiré de la ville $prevName',
          type: 'city_assignment',
          targetUserId: userId,
        );
      }

      showSnackHelper(context, '✅ ${user.name} mis à jour');
    } catch (e) {
      showSnackHelper(context, 'Erreur: $e', isError: true);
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
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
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

      // === ton bouton flottant ajouté ici ===
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openSheet(context, const AllUsersList()),
        icon: const Icon(Icons.group),
        label: const Text('Utilisateurs'),
        backgroundColor: const Color(0xFF1A237E),
        foregroundColor: Colors.white,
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
                    const Text(
                      'Panel Administrateur',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Gestion des villes & utilisateurs',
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
                // Notifications
                if (uid != null)
                  _buildActionButton(
                    context: context,
                    icon: Icons.notifications_none_rounded,
                    label: 'Notifications',
                    onTap: () => _showNotificationsPanel(context, uid),
                    badge: StreamBuilder<int>(
                      stream: _notif.getUnreadNotificationsCount(uid),
                      builder: (context, snap) {
                        final unread = snap.data ?? 0;
                        if (unread > 0) {
                          return _buildCounterBadge('$unread');
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                if (uid != null) const SizedBox(width: 6),

                // Historique

                const SizedBox(width: 6),

                // ✅ BOUTON AJOUTÉ : Historique Global
                _buildActionButton(
                  context: context,
                  icon: Icons.history_toggle_off_rounded,
                  label: 'Hist. Global',
                  onTap: () => _showGlobalHistoryPanel(context),
                ),
                const SizedBox(width: 6),

                // Ajouter ville
                _buildActionButton(
                  context: context,
                  icon: Icons.add_location_alt_outlined,
                  label: 'Ville',
                  onTap: () => showAddCityDialog(
                    context,
                    _service,
                        (String m, {bool isError = false}) => showSnackHelper(context, m, isError: isError),
                  ),
                ),
                const SizedBox(width: 6),

                // Ajouter utilisateur
                _buildActionButton(
                  context: context,
                  icon: Icons.person_add_rounded,
                  label: 'Utilisateur',
                  onTap: () => showAddUserDialog(
                    context,
                    _service,
                        (String m, {bool isError = false}) => showSnackHelper(context, m, isError: isError),
                  ),
                ),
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
  Widget _buildStatisticsSection(List<User> users, List<City> cities) {
    final assignedUsers = users.where((u) => u.cityId?.isNotEmpty ?? false).length;
    final unassignedUsers = users.length - assignedUsers;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: _buildStatCard(
              icon: Icons.people_rounded,
              title: 'Utilisateurs',
              value: '${users.length}',
              subtitle: '$assignedUsers affectés',
              color: Colors.blue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildStatCard(
              icon: Icons.location_city_rounded,
              title: 'Villes',
              value: '${cities.length}',
              subtitle: 'Actives',
              color: Colors.green,
            ),
          ),
          const SizedBox(width: 12),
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
  }) {
    return Container(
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
  }

  // Users Section
  Widget _buildUsersSection() {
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
          users: _users,
          cities: _cities,
          onAssign: _assignUserToCityAndNotify,
          onShowHistory: () => showAdminHistoryPanel(context, _service),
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
        showSnackHelper(context, 'Ville "${c.name}" supprimée');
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
              'Aucune ville',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A237E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Ajoutez votre première ville en cliquant sur le bouton "Ville" ci-dessus',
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
      // ✅ SIMPLIFICATION : Juste signOut(), HomeGate gère le reste
      await fa.FirebaseAuth.instance.signOut();
      // HomeGate écoute authStateChanges et redirigera automatiquement
    } catch (e) {
      if (!context.mounted) return;
      showSnackHelper(context, 'Erreur lors de la déconnexion: $e', isError: true);
    }
  }

  // === ✅ MÉTHODE AJOUTÉE : Panneau Historique Global ===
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
                        'Historique Global des Villes',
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
              Expanded(
                child: GlobalCityHistoryList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // === Panneau notifications (liste + actions) - VERSION OPTIMISÉE
  void _showNotificationsPanel(BuildContext context, String userId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.8,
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
            mainAxisSize: MainAxisSize.min,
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
                        Icons.notifications_rounded,
                        color: Color(0xFF1A237E),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Notifications',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A237E),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        try {
                          await _notif.markAllAsRead(userId);
                        } catch (_) {}
                      },
                      icon: const Icon(Icons.done_all, size: 16),
                      label: const Text('Tout lire', style: TextStyle(fontSize: 12)),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF1A237E),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 22),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              Expanded(
                child: StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _notif.getUserNotifications(userId),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final items = snap.data ?? [];
                    if (items.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.notifications_off_outlined,
                              size: 56,
                              color: Colors.grey.shade300,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Aucune notification',
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.separated(
                      controller: controller,
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final it = items[i];
                        final id = (it['id'] as String?) ?? '';
                        final title = (it['title'] as String?) ?? 'Notification';
                        final body = (it['body'] as String?) ?? '';
                        final isRead = (it['read'] as bool?) ?? false;

                        final formatted = (it['formattedTime'] as String?) ??
                            (() {
                              final ts = it['bestTimestamp'] as Timestamp?;
                              if (ts == null) return 'Date inconnue';
                              final d = ts.toDate();
                              final m = d.minute.toString().padLeft(2, '0');
                              final h = d.hour.toString().padLeft(2, '0');
                              return '${d.day}/${d.month}/${d.year} à $h:$m';
                            })();

                        return Container(
                          decoration: BoxDecoration(
                            color: isRead ? Colors.white : const Color(0xFF1A237E).withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isRead ? Colors.grey.shade200 : const Color(0xFF1A237E).withOpacity(0.2),
                            ),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isRead
                                    ? Colors.grey.shade100
                                    : const Color(0xFF1A237E).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                isRead ? Icons.notifications_none : Icons.notifications_active,
                                color: isRead ? Colors.grey : const Color(0xFF1A237E),
                                size: 20,
                              ),
                            ),
                            title: Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (body.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    body,
                                    style: const TextStyle(fontSize: 12),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                                const SizedBox(height: 4),
                                Text(
                                  formatted,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!isRead)
                                  IconButton(
                                    tooltip: 'Marquer comme lu',
                                    icon: const Icon(Icons.done_all, size: 18, color: Color(0xFF1A237E)),
                                    onPressed: () async {
                                      try {
                                        await _notif.markAsRead(id);
                                      } catch (_) {}
                                    },
                                    constraints: const BoxConstraints(),
                                    padding: const EdgeInsets.all(8),
                                  ),
                                IconButton(
                                  tooltip: 'Supprimer',
                                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                  onPressed: () async {
                                    try {
                                      await _notif.deleteNotification(id);
                                    } catch (_) {}
                                  },
                                  constraints: const BoxConstraints(),
                                  padding: const EdgeInsets.all(8),
                                ),
                              ],
                            ),
                            onTap: () async {
                              if (!isRead && id.isNotEmpty) {
                                try {
                                  await _notif.markAsRead(id);
                                } catch (_) {}
                              }
                            },
                          ),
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
}