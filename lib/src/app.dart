import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth/login_page.dart';
// ⬇️ remplace cet import
// import 'home/home_page.dart';
import 'home/home_gate.dart'; // <- la nouvelle passerelle Admin/User

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Auth Demo',
      debugShowCheckedModeBanner: false,
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (_, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          // ⬇️ si pas connecté -> LoginPage, sinon -> HomeGate (redirige vers AdminHomePage ou UserHomePage)
          return snap.data == null ? const LoginPage() : const HomeGate();
        },
      ),
    );
  }
}
