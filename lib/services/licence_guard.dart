import 'package:admin_pharmacie/dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:admin_pharmacie/screens/activation_screen.dart'; // L'écran de blocage ci-dessus
import 'package:admin_pharmacie/screens/login_screen.dart'; // Ton écran de login

class LicenseGuard extends StatelessWidget {
  const LicenseGuard({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    // 1. Pas connecté ? -> Login direct
    if (user == null) return const LoginScreen();

    // 2. Connecté ? -> On vérifie s'il a une licence À LUI
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('activations')
          .where('linkedUserId', isEqualTo: user.uid)
          .limit(1)
          .snapshots(),
      builder: (context, snapshot) {
        // Chargement...
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // 3. LE VERDICT
        // Si la liste est vide, il n'a pas activé de borne -> BLOCAGE
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const ActivationScreen();
        }

        // Si on trouve une licence -> DASHBOARD OUVERT
        return const DashboardScreen();
      },
    );
  }
}
