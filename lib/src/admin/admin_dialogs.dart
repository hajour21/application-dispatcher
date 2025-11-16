import 'package:flutter/material.dart';
import '../../models/user.dart';
import '../services/firestore_service.dart';



void showAddCityDialog(BuildContext context, FirestoreService service, void Function(String,{bool isError}) showSnack) {
  final controller = TextEditingController();
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Nouvelle Ville'),
      content: TextField(controller: controller, autofocus: true, decoration: const InputDecoration(labelText: 'Nom', border: OutlineInputBorder())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        ElevatedButton(
          onPressed: () async {
            final name = controller.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(context);
            await service.addCity(name);
            showSnack('Ville "$name" créée avec succès');
          },
          child: const Text('Créer'),
        ),
      ],
    ),
  );
}

void showAddUserDialog(BuildContext context, FirestoreService service, void Function(String,{bool isError}) showSnack) {
  final nameController = TextEditingController();
  final emailController = TextEditingController();

  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Nouvel Utilisateur'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: nameController, autofocus: true, decoration: const InputDecoration(labelText: 'Nom', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: emailController, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()), keyboardType: TextInputType.emailAddress),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        ElevatedButton(
          onPressed: () async {
            final name = nameController.text.trim();
            final email = emailController.text.trim();
            if (name.isEmpty || email.isEmpty) return;
            Navigator.pop(context);
            await service.addUser(User(id: '', name: name, email: email, cityId: null));
            showSnack('Utilisateur "$name" créé avec succès');
          },
          child: const Text('Créer'),
        ),
      ],
    ),
  );
}