// lib/src/home/home_shared.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/auth_service.dart';
import '../services/notification_service.dart';

// ---------- AppBar Badge ----------
class NotifBell extends StatelessWidget {
  final int unreadCount;
  final VoidCallback onTap;
  const NotifBell({super.key, required this.unreadCount, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      IconButton(icon: const Icon(Icons.notifications), onPressed: onTap),
      if (unreadCount > 0)
        Positioned(
          right: 8, top: 8,
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
            constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
            child: Text(unreadCount > 9 ? '9+' : unreadCount.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ),
    ]);
  }
}

// ---------- Sections ----------
class SectionHeader extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  const SectionHeader({super.key, required this.icon, required this.color, required this.title});
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Icon(icon, color: color, size: 20),
      const SizedBox(width: 8),
      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    ]);
  }
}

// ---------- Cartes ----------
class WelcomeCard extends StatelessWidget {
  final String name;
  final bool isAdmin;
  final String? userCity;
  const WelcomeCard({super.key, required this.name, required this.isAdmin, required this.userCity});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: isAdmin ? Colors.red.shade50 : Colors.blue.shade50,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              backgroundColor: isAdmin ? Colors.red : Colors.blue,
              child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white,fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Bienvenue, $name!', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold), maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Text(isAdmin ? 'Mode Administrateur' : 'Mode Utilisateur',
                style: TextStyle(fontSize: 14, color: isAdmin ? Colors.red : Colors.blue, fontWeight: FontWeight.w500),
              ),
            ])),
          ]),
          const SizedBox(height: 12),
          if (userCity != null)
            _pill(icon: Icons.verified, label: 'Affecté à $userCity', bg: Colors.green.shade100, border: Colors.green.shade300, fg: Colors.green.shade800)
          else if (!isAdmin)
            _pill(icon: Icons.location_off, label: 'En attente d\'affectation', bg: Colors.orange.shade100, border: Colors.orange.shade300, fg: Colors.orange.shade800),
        ]),
      ),
    );
  }

  Widget _pill({required IconData icon, required String label, required Color bg, required Color border, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20), border: Border.all(color: border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: fg),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w500, fontSize: 12)),
      ]),
    );
  }
}

class InfoCard extends StatelessWidget {
  final Map<String, dynamic> userData;
  final String? userCity;
  final bool isAdmin;
  const InfoCard({super.key, required this.userData, required this.userCity, required this.isAdmin});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.person_outline, color: Colors.blue, size: 20),
            SizedBox(width: 8),
            Flexible(child: Text('📋 Informations personnelles', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ]),
          const SizedBox(height: 16),
          _row('👤 Nom complet', userData['name']),
          _row('📧 Adresse email', userData['email']),
          _row('📞 Téléphone', userData['phone'] ?? 'Non renseigné'),
          _row('🎯 Rôle', (userData['role']?.toString().toUpperCase())),
          if (userCity != null)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.green.shade200)),
              child: Row(children: [
                Icon(Icons.location_city, color: Colors.green.shade700, size: 20),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('🏙️ Ville actuelle', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade700, fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(userCity!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500), maxLines: 2, overflow: TextOverflow.ellipsis),
                ])),
              ]),
            )
          else if (!isAdmin)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.orange.shade200)),
              child: const Row(children: [
                Icon(Icons.location_off, color: Colors.orange, size: 20),
                SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('🏙️ Statut ville', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange, fontSize: 14)),
                  SizedBox(height: 4),
                  Text('En attente d\'affectation à une ville', style: TextStyle(fontSize: 12)),
                ])),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _row(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(width: 110, child: Text('')),
        Expanded(child: Row(children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.grey, fontSize: 14)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(value ?? 'Non défini', style: const TextStyle(fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis)),
        ])),
      ]),
    );
  }
}

class ActionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final String subtitle;
  final VoidCallback onTap;
  const ActionCard({super.key, required this.title, required this.icon, required this.color, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, size: 24, color: color),
            ),
            const SizedBox(height: 8),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: Colors.grey), maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ),
    );
  }
}

class CityHighlightCard extends StatelessWidget {
  final String? userCity;
  final VoidCallback onTap;
  const CityHighlightCard({super.key, required this.userCity, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasCity = userCity != null;
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 150, width: double.infinity, padding: const EdgeInsets.all(16),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(hasCity ? Icons.location_city : Icons.location_city_outlined, size: 40, color: hasCity ? Colors.green.shade600 : Colors.blue.shade600),
            const SizedBox(height: 12),
            Text(hasCity ? userCity! : 'Ma ville', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: hasCity ? Colors.green : Colors.blue), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 6),
            const Text('Dernière ville affectée', style: TextStyle(color: Colors.grey, fontSize: 14), textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }
}

// ---------- Panels : Notifications ----------
class NotificationsPanel extends StatelessWidget {
  final NotificationService notificationService;
  final String? currentUserId;
  final VoidCallback? onAllRead;
  const NotificationsPanel({super.key, required this.notificationService, required this.currentUserId, this.onAllRead});

  String _formatDate(dynamic ts) {
    if (ts == null) return 'Date inconnue';
    try {
      if (ts is Timestamp) return DateFormat('dd/MM/yyyy HH:mm').format(ts.toDate());
      if (ts is DateTime) return DateFormat('dd/MM/yyyy HH:mm').format(ts);
      return 'Format invalide';
    } catch (_) { return 'Erreur date'; }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20))),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('🔔 Notifications', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Row(children: [
            if (currentUserId != null)
              TextButton(
                onPressed: () async {
                  await notificationService.markAllAsRead(currentUserId!);
                  onAllRead?.call();
                },
                child: const Text('Tout marquer comme lu'),
              ),
            IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
          ]),
        ]),
        const SizedBox(height: 16),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: currentUserId != null ? notificationService.getUserNotifications(currentUserId!) : Stream.value([]),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              final items = snap.data ?? [];
              if (items.isEmpty) return _empty(icon: Icons.notifications_off, title: 'Aucune notification', sub: 'Les nouvelles notifications apparaîtront ici');
              return ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final n = items[i];
                  final isRead = n['read'] == true;
                  final icon = n['icon'] ?? '🔔';
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: isRead ? Colors.white : Colors.blue.shade50,
                    child: ListTile(
                      leading: CircleAvatar(backgroundColor: isRead ? Colors.grey.shade200 : Colors.blue.shade100, child: Text(icon, style: const TextStyle(fontSize: 16))),
                      title: Text(n['title'] ?? 'Notification', style: TextStyle(fontWeight: isRead ? FontWeight.normal : FontWeight.bold)),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n['body'] ?? ''),
                        const SizedBox(height: 4),
                        Text(_formatDate(n['timestamp']), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      ]),
                      trailing: !isRead
                          ? IconButton(icon: const Icon(Icons.mark_email_read, size: 20), onPressed: () => notificationService.markAsRead(n['id']))
                          : IconButton(icon: const Icon(Icons.delete, size: 20), onPressed: () => notificationService.deleteNotification(n['id'])),
                      onTap: () { if (!isRead) notificationService.markAsRead(n['id']); },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _empty({required IconData icon, required String title, required String sub}) {
    return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 64, color: Colors.grey.shade400),
      const SizedBox(height: 16),
      Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey)),
      const SizedBox(height: 8),
      Text(sub, style: const TextStyle(fontSize: 14, color: Colors.grey), textAlign: TextAlign.center),
    ]));
  }
}

// ---------- Panels : Historique ----------
// ---------- Panels : Historique ----------
class HistoryPanel extends StatelessWidget {
  final AuthService authService;
  final bool isAdmin;
  final String? currentUserId;
  const HistoryPanel({
    super.key,
    required this.authService,
    required this.isAdmin,
    required this.currentUserId,
  });

  String _formatDate(dynamic ts) {
    if (ts == null) return 'Date inconnue';
    try {
      if (ts is Timestamp) return DateFormat('dd/MM/yyyy HH:mm').format(ts.toDate());
      if (ts is DateTime) return DateFormat('dd/MM/yyyy HH:mm').format(ts);
      return 'Format invalide';
    } catch (_) {
      return 'Erreur date';
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = isAdmin
        ? authService.streamAllCityHistory()
        : authService.streamUserCityHistory(currentUserId!);

    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(isAdmin ? '📋 Historique Global' : '📋 Mon Historique',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: stream,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items = snap.data ?? [];
                if (items.isEmpty) {
                  return _empty(
                    icon: Icons.history_toggle_off,
                    title: 'Aucun historique',
                    sub: isAdmin
                        ? 'Les changements d’affectation apparaîtront ici'
                        : 'Vos changements de ville apparaîtront ici',
                  );
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final h = items[i];
                    final type = h['type'] ?? 'city_change';
                    final cityName = h['cityName'] ?? 'Ville inconnue';
                    final userName = h['userName'] ?? 'Utilisateur inconnu';
                    final previousCity = h['previousCityName'] ?? 'Aucune';
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: Icon(
                          type == 'new_assignment' ? Icons.add_circle : Icons.change_circle,
                          color: type == 'new_assignment' ? Colors.green : Colors.blue,
                        ),
                        title: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isAdmin)
                              Text(userName,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis),
                            Text(
                              type == 'new_assignment'
                                  ? 'Affecté à $cityName'
                                  : 'Changement: $previousCity → $cityName',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Par: ${h['assignedBy'] ?? 'Système'}'),
                            const SizedBox(height: 4),
                            Text(_formatDate(h['timestamp']),
                                style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                        trailing: Icon(
                          isAdmin ? Icons.admin_panel_settings : Icons.person,
                          color: isAdmin ? Colors.red : Colors.blue,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty({required IconData icon, required String title, required String sub}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text(title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey),
              textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(sub, style: const TextStyle(fontSize: 14, color: Colors.grey), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
