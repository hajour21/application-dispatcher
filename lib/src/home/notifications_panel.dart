// lib/src/home/notifications_panel.dart
import 'package:flutter/material.dart';
import '../services/notification_service.dart';

class NotificationsPanel extends StatelessWidget {
  final NotificationService notificationService;
  final String currentUserId;
  final VoidCallback? onAllRead;

  const NotificationsPanel({
    super.key,
    required this.notificationService,
    required this.currentUserId,
    this.onAllRead,
  });

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, controller) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 8),
            ListTile(
              title: const Text('🔔 Mes notifications', style: TextStyle(fontWeight: FontWeight.bold)),
              trailing: TextButton(
                onPressed: () async {
                  await notificationService.markAllAsRead(currentUserId);
                  onAllRead?.call();
                },
                child: const Text('Tout marquer lu'),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: notificationService.getUserNotifications(currentUserId),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final items = snap.data ?? [];
                  if (items.isEmpty) {
                    return const Center(child: Text('Aucune notification'));
                  }
                  return ListView.builder(
                    controller: controller,
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final n = items[i];
                      final id    = n['id'] as String;
                      final title = n['title'] as String? ?? '(Sans titre)';
                      final body  = n['body']  as String? ?? '';
                      final icon  = n['icon']  as String? ?? '📢';
                      final read  = (n['read'] as bool?) ?? false;
                      final time  = n['formattedTime'] as String? ?? '';

                      return Dismissible(
                        key: ValueKey(id),
                        background: Container(color: Colors.red, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
                        direction: DismissDirection.endToStart,
                        confirmDismiss: (_) async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (_) => AlertDialog(
                              title: const Text('Supprimer'),
                              content: const Text('Supprimer cette notification ?'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
                                TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer')),
                              ],
                            ),
                          );
                          return ok ?? false;
                        },
                        onDismissed: (_) async {
                          await notificationService.deleteNotification(id);
                        },
                        child: ListTile(
                          leading: Text(icon, style: const TextStyle(fontSize: 24)),
                          title: Text(title, style: TextStyle(fontWeight: read ? FontWeight.normal : FontWeight.bold)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (body.isNotEmpty) Text(body),
                              if (time.isNotEmpty) Text(time, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                            ],
                          ),
                          trailing: !read ? IconButton(
                            icon: const Icon(Icons.mark_email_read_outlined),
                            onPressed: () => notificationService.markAsRead(id),
                            tooltip: 'Marquer comme lue',
                          ) : null,
                          onTap: () => notificationService.markAsRead(id),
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
    );
  }
}
