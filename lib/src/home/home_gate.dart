// lib/src/home/home_gate.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../admin/admin_page.dart';
import '../manager/manager_page.dart';
import '../auth/login_page.dart'; // ✅ IMPORT AJOUTÉ
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import 'user_home_page.dart';

class HomeGate extends StatefulWidget {
  const HomeGate({super.key});
  @override
  State<HomeGate> createState() => _HomeGateState();
}

class _HomeGateState extends State<HomeGate> {
  final AuthService _auth = AuthService();
  final NotificationService _notificationService = NotificationService();

  Map<String, dynamic>? _userData;
  String? _userCity;
  bool _loading = true;
  int _unread = 0;

  // Listeners
  StreamSubscription<int>? _unreadSub;
  StreamSubscription<User?>? _authSub;

  // 🔐 Garde de session pour éviter setState après signOut / courses async
  int _session = 0;

  @override
  void initState() {
    super.initState();
    _startAuthListener();     // écoute connexion/déconnexion
    _loadUserData();          // charge doc user + cityName
    _startUnreadListener();   // écoute compteur de notifs
  }

  void _startAuthListener() {
    _authSub?.cancel();
    _authSub = FirebaseAuth.instance.authStateChanges().listen((u) {
      if (!mounted) return;

      // Invalide toutes les tâches async en vol
      _session++;

      if (u == null) {
        // ✅ utilisateur déconnecté : coupe les streams + reset état
        _unreadSub?.cancel();
        setState(() {
          _userData = null;
          _userCity = null;
          _unread = 0;
          _loading = false;
        });

        // ✅ REDIRECTION VERS LOGIN - CORRECTION AJOUTÉE
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const LoginPage()),
                (route) => false,
          );
        });
      } else {
        // ✅ utilisateur connecté : recharge
        _loadUserData();
        _startUnreadListener();
      }
    });
  }

  void _startUnreadListener() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _unreadSub?.cancel();
    _unreadSub = _notificationService
        .getUnreadNotificationsCount(user.uid)
        .listen((count) {
      if (mounted) {
        setState(() => _unread = count);
      }
    });
  }

  Future<void> _loadUserData() async {
    final mySession = _session; // snapshot de session
    if (mounted) setState(() => _loading = true);

    try {
      final data = await _auth.getCurrentUserData();

      // Si signOut() a eu lieu entre-temps, on sort
      if (mySession != _session || !mounted) return;

      if (data == null) {
        setState(() {
          _userData = null;
          _userCity = null;
          _loading = false;
        });
        return;
      }

      String? cityName;
      final cityId = data['cityId'] as String?;
      if (cityId != null && cityId.isNotEmpty) {
        final name = await _auth.getCityNameById(cityId);
        if (mySession != _session || !mounted) return;
        cityName = name;
      }

      setState(() {
        _userData = data;
        _userCity = cityName;
        _loading = false;
      });
    } catch (_) {
      if (mySession != _session || !mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Êtes-vous sûr de vouloir vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );

    if (ok == true) {
      // 🔐 invalide toute réponse async en vol + coupe les streams
      _session++;
      _unreadSub?.cancel();

      await FirebaseAuth.instance.signOut();
      // La redirection est maintenant gérée par authStateChanges() + la nouvelle logique
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _unreadSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_userData == null) {
      // Cas où le doc utilisateur n'est pas trouvé (ou en cours d'effacement)
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Utilisateur introuvable'),
              const SizedBox(height: 8),
              TextButton(onPressed: _loadUserData, child: const Text('Réessayer')),
              if (FirebaseAuth.instance.currentUser != null)
                TextButton(onPressed: _logout, child: const Text('Se déconnecter')),
            ],
          ),
        ),
      );
    }

    // ✅ Routage par rôle
    final role = (_userData?['role'] as String?) ?? '';
    if (role == AuthService.roleAdmin) {
      return const AdminPage();
    }
    if (role == AuthService.roleManager) {
      return const ManagerPage();
    }

    // Rôle "user" (ou fallback)
    return UserHomePage(
      userData: _userData!,
      userCity: _userCity,
      unreadCount: _unread,
      onLogout: _logout,
      onReloadUserData: _loadUserData,
    );
  }
}