import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

import 'package:admin_pharmacie/utils/url_strategy_native.dart'
    if (dart.library.html) 'package:admin_pharmacie/utils/url_strategy_web.dart';

import 'package:admin_pharmacie/dashboard_screen.dart';
import 'package:admin_pharmacie/screens/login_screen.dart';
import 'package:admin_pharmacie/superAdmin/super_admin_screen.dart';
import 'package:admin_pharmacie/screens/activation_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  /*
  try {
    await FirebaseAppCheck.instance.activate(
      // WEB
      providerWeb: ReCaptchaV3Provider(
        '6Leta0wsAAAAABTz7FWH1RGxPjGPsW2yr16mehJd',
      ),
      // ANDROID
      providerAndroid: const AndroidPlayIntegrityProvider(),
      // IOS
      providerApple: const AppleDeviceCheckProvider(),
    );
  } catch (e) {
    // Si ça plante, on continue quand même le chargement de l'appli
    print("⚠️ Erreur d'initialisation App Check : $e");
  }
  */

  configureUrlStrategy();
  runApp(const AdminApp());
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  static const Color primaryColor = Color(0xFF12177B);
  static const Color scaffoldBg = Color(0xFFF4F8F7);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KapsulTech Manager',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: scaffoldBg,
        primaryColor: primaryColor,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          primary: primaryColor,
          surface: Colors.white,
          background: scaffoldBg,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          PointerDeviceKind.mouse,
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.unknown,
        },
      ),
      home: const AuthWrapper(),
    );
  }
}

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.red[50],
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_person, size: 80, color: Colors.red),
              const SizedBox(height: 20),
              const Text(
                "Compte Suspendu",
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
              const SizedBox(height: 15),
              const Text(
                "Votre abonnement a expiré ou votre compte a été gelé par l'administrateur.\n\nVeuillez régulariser votre situation pour accéder à vos données.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.black87),
              ),
              const SizedBox(height: 40),
              ElevatedButton.icon(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                },
                icon: const Icon(Icons.logout),
                label: const Text("Se déconnecter"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  static const String adminEmail = "contact@pharmakode.dz";

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData) {
          final user = snapshot.data!;
          final userEmail = user.email?.toLowerCase().trim();

          if (userEmail == adminEmail.toLowerCase()) {
            return const SuperAdminScreen();
          }

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('activations')
                .where('linkedUserId', isEqualTo: user.uid)
                .limit(1)
                .snapshots(),
            builder: (context, licenseSnapshot) {
              if (licenseSnapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              if (!licenseSnapshot.hasData ||
                  licenseSnapshot.data!.docs.isEmpty) {
                return const ActivationScreen();
              }

              final doc = licenseSnapshot.data!.docs.first;
              final data = doc.data() as Map<String, dynamic>;
              final isFrozen = data['isFrozen'] ?? false;

              if (isFrozen) {
                return const BlockedScreen();
              } else {
                return const DashboardScreen();
              }
            },
          );
        }

        return const LoginScreen();
      },
    );
  }
}
