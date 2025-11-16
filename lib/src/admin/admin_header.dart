import 'package:flutter/material.dart';
import '../../models/user.dart';
import '../../models/city.dart';

class AdminHeader extends StatelessWidget {
  final List<User> users;
  final List<City> cities;
  const AdminHeader({super.key, required this.users, required this.cities});

  @override
  Widget build(BuildContext context) {
    final assigned = users.where((u) => (u.cityId ?? '').isNotEmpty).length;
    final unassigned = users.length - assigned;

    Widget stat(String title, int count, IconData icon) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: const BoxDecoration(color: Colors.blue, shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
        const SizedBox(height: 4),
        Text('$count', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue)),
        const SizedBox(height: 2),
        Text(title, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: Colors.blue[50],
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              stat('Utilisateurs', users.length, Icons.people),
              stat('Villes', cities.length, Icons.location_city),
              stat('Affectés', assigned, Icons.check_circle),
              stat('Non affectés', unassigned, Icons.person_off),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(10),
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          color: Colors.orange[50],
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info, color: Colors.orange, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('DRAG & DROP : Glissez les utilisateurs vers les villes',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange)),
                    SizedBox(height: 2),
                    Text('CLIQUEZ : Sur un utilisateur pour voir ses détails et affectation',
                        style: TextStyle(fontSize: 10, color: Colors.orange)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}