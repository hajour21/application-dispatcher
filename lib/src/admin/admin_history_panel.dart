import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';


import '../services/firestore_service.dart';
import 'admin_helpers.dart';

void showAdminHistoryPanel(BuildContext context, FirestoreService service) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => SizedBox(
      height: MediaQuery.of(context).size.height * 0.8,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text('📋 Historique des Affectations', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: service.streamAllCityHistory(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  return const Center(child: Text('Aucun historique'));
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final it = items[i];
                    final action = (it['action'] as String?) ?? '';
                    final userName = (it['userName'] as String?) ?? 'Utilisateur';
                    final changedBy = (it['changedBy'] as String?) ?? 'Système';
                    final changedAt = it['changedAt'] as Timestamp?;
                    final style = _styleFor(action);

                    return ListTile(
                      leading: CircleAvatar(backgroundColor: style.$1.withOpacity(0.2), child: Icon(style.$2, color: style.$1)),
                      title: Text(userName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Action: ${it['actionDescription'] ?? action}'),
                          Text('Par: $changedBy'),
                          Text('Le: ${formatTimestamp(changedAt)}'),
                        ],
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

(Color, IconData) _styleFor(String action) {
  switch (action) {
    case 'assigned': return (Colors.green, Icons.person_add);
    case 'removed':  return (Colors.orange, Icons.person_remove);
    case 'moved':    return (Colors.blue, Icons.swap_horiz);
    default:         return (Colors.grey, Icons.history);
  }
}