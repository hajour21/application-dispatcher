// lib/src/routes/app_routes.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fa;

// ⚠️ On importe ces deux pages avec alias pour éviter les conflits de nom
import '../../src/admin/admin_page.dart' as admin;
import '../../src/auth/login_page.dart' as auth;

import '../home/home_gate.dart';
import '../auth/register_page.dart';
import '../home/user_home_page.dart';
import '../home/user_city_page.dart';

class Routes {
  static const login     = '/login';
  static const register  = '/register';
  static const gate      = '/gate';        // décide Admin vs User
  static const admin     = '/admin';
  static const userHome  = '/user/home';
  static const userCity  = '/user/city';
}

Route<dynamic> appOnGenerateRoute(RouteSettings settings) {
  switch (settings.name) {
    case Routes.login:
      return _page(const auth.LoginPage(), settings); // <- alias auth
    case Routes.register:
      return _page(const RegisterPage(), settings);
    case Routes.gate:
      return _page(const HomeGate(), settings);
    case Routes.admin:
      return _page(const admin.AdminPage(), settings); // <- alias admin
    case Routes.userHome:
      return _page(
        UserHomePage(
          userData: const {},
          userCity: null,
          unreadCount: 0,
          onLogout: () async => fa.FirebaseAuth.instance.signOut(),
          onReloadUserData: () async {},
        ),
        settings,
      );
    case Routes.userCity:
      return _page(const UserCityPage(), settings);
    default:
    // Fallback sûr vers la page de login
      return _page(const auth.LoginPage(), settings);
  }
}

PageRoute _page(Widget child, RouteSettings settings) =>
    MaterialPageRoute(builder: (_) => child, settings: settings);
