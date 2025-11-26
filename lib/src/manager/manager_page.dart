import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'; // ✅ IMPORT AJOUTÉ
import '../services/auth_service.dart';
import 'widgets/manager_header_card.dart';
import 'tabs/all_users_list.dart';
import 'tabs/global_city_history_list.dart';
import 'tabs/cities_users_tab.dart'; // ✅

class ManagerPage extends StatefulWidget {
  const ManagerPage({super.key});
  @override
  State<ManagerPage> createState() => _ManagerPageState();
}

class _ManagerPageState extends State<ManagerPage> {
  final _auth = AuthService();

  String? _cityId;
  String _cityName = 'Aucune';
  String _managerName = '';
  String _managerEmail = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadMe();
  }

  Future<void> _loadMe() async {
    setState(() => _loading = true);
    try {
      final me = await _auth.getCurrentUserData();
      final cityId = me?['cityId'] as String? ?? '';
      final cityName = cityId.isNotEmpty
          ? (await _auth.getCityNameById(cityId)) ?? cityId
          : 'Aucune';

      if (!mounted) return;
      setState(() {
        _cityId = cityId.isEmpty ? null : cityId;
        _cityName = cityName;
        _managerName = (me?['name'] ?? '') as String;
        _managerEmail = (me?['email'] ?? '') as String;
        _loading = false;
      });
    } catch (e) {
      debugPrint('❌ Erreur lors du chargement: $e');
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur de chargement : $e')),
      );
    }
  }

  // ===================== Déconnexion SIMPLIFIÉE =====================
  Future<void> _showLogoutDialog(BuildContext context) async {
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
            child: const Text('Annuler', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await _logout();
    }
  }

  Future<void> _logout() async {
    try {
      // ✅ SIMPLIFICATION : Juste signOut(), HomeGate gère le reste
      await FirebaseAuth.instance.signOut();
      // HomeGate écoute authStateChanges et redirigera automatiquement
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur de déconnexion : $e')),
      );
    }
  }
  // =======================================================

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1A237E), Color(0xFF0D47A1), Color(0xFF01579B)],
            ),
          ),
          child: const Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1A237E), Color(0xFF0D47A1), Color(0xFF01579B)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header avec titre et actions
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.admin_panel_settings, color: Colors.white, size: 32),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Espace Manager',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            'Lecture seule',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white.withOpacity(0.8),
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.white, size: 28),
                      onPressed: _loadMe,
                      tooltip: 'Actualiser',
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.logout, color: Colors.white, size: 28),
                      onPressed: () => _showLogoutDialog(context),
                      tooltip: 'Déconnexion',
                    ),
                  ],
                ),
              ),

              // Contenu principal
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadMe,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(30),
                        topRight: Radius.circular(30),
                      ),
                    ),
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        // Card d'en-tête manager
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.08),
                                blurRadius: 15,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: ManagerHeaderCard(
                            managerName: _managerName,
                            managerEmail: _managerEmail,
                            cityName: _cityName,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Onglets
                        _buildTabsSection(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabsSection() {
    return DefaultTabController(
      length: 3, // ✅ 3 onglets
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF5F5F5),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: TabBar(
                indicator: BoxDecoration(
                  color: const Color(0xFF1A237E),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                labelColor: Colors.white,
                unselectedLabelColor: const Color(0xFF1A237E),
                indicatorSize: TabBarIndicatorSize.tab,
                tabs: const [
                  Tab(icon: Icon(Icons.people), text: 'Ouvriers'),
                  Tab(icon: Icon(Icons.location_city), text: 'Projets & affectations'), // ✅
                  Tab(icon: Icon(Icons.history), text: 'Historique global'),
                ],
              ),
            ),
            SizedBox(
              height: 520,
              child: const TabBarView(
                children: [
                  AllUsersList(),
                  CitiesUsersTab(),       // ✅ NOUVEL ONGLET
                  GlobalCityHistoryList(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

}