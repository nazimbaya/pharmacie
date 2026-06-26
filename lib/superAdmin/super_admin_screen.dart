import 'dart:math';

import 'package:admin_pharmacie/superAdmin/partnarship_screen.dart';
import 'package:admin_pharmacie/superAdmin/screen_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:intl/intl.dart';

import 'package:admin_pharmacie/main.dart';

class SuperAdminScreen extends StatefulWidget {
  const SuperAdminScreen({super.key});

  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _generateRandomCode();
  }

  void _generateRandomCode() {
    const chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    final random = Random();
    String code = "";
    for (int i = 0; i < 4; i++) {
      code += chars[random.nextInt(chars.length)];
    }
    code += "-";
    for (int i = 0; i < 4; i++) {
      code += chars[random.nextInt(chars.length)];
    }
    setState(() => _codeController.text = code);
  }

  // --- ACTIONS ---

  Future<void> _toggleFreeze(String docId, bool currentStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('activations')
          .doc(docId)
          .update({'isFrozen': !currentStatus});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Erreur: $e")));
      }
    }
  }

  Future<void> _deleteLicense(String docId) async {
    Navigator.pop(context);
    setState(() => _isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('activations')
          .doc(docId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Licence supprimée")));
      }
    } catch (e) {
      print(e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _confirmDelete(BuildContext context, String docId, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Supprimer définitivement ?"),
        content: Text("Vous allez supprimer la licence de '$name'."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Annuler"),
          ),
          ElevatedButton(
            onPressed: () => _deleteLicense(docId),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text("SUPPRIMER"),
          ),
        ],
      ),
    );
  }

  Future<void> _createLicense() async {
    if (_nameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Nom manquant"),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance
          .collection('activations')
          .doc(_codeController.text.trim())
          .set({
            'code': _codeController.text.trim(),
            'pharmacyName': _nameController.text.trim(),
            'isUsed': false,
            'isFrozen': false,
            'linkedUserId': null,
            'linkedUserEmail': null,
            'createdAt': FieldValue.serverTimestamp(),
            'createdBy': FirebaseAuth.instance.currentUser?.email,
          });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Licence créée !"),
            backgroundColor: Colors.green,
          ),
        );
        _nameController.clear();
        _generateRandomCode();

        if (MediaQuery.of(context).size.width < 900) {
          Navigator.pop(context);
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur: $e"), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- WIDGETS BUILDER ---

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: AdminApp.scaffoldBg,
      appBar: AppBar(
        title: const Text(
          "Super Admin",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PartnershipsScreen(),
                ), // 👈 Assure-toi d'importer la classe
              );
            },
            icon: const Icon(
              Icons.verified,
            ), // Icône Badge de vérification (style marque)
            tooltip: "Gérer les Logos Marques",
          ),
          // 👇 --- NOUVEAU BOUTON GESTION PUBS --- 👇
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ScreensaverAdmin()),
              );
            },
            icon: const Icon(Icons.campaign), // Icône de mégaphone ou TV
            tooltip: "Gérer l'Écran de Veille",
          ),

          const SizedBox(width: 10), // Un peu d'espace
          // 👇 --- BOUTON DÉCONNEXION (DÉJÀ LÀ) --- 👇
          IconButton(
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout),
            tooltip: "Se déconnecter",
          ),
          const SizedBox(width: 10),
        ],
      ),
      floatingActionButton: isDesktop
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showCreateSheet(context),
              label: const Text("Nouvelle Licence"),
              icon: const Icon(Icons.add),
              backgroundColor: AdminApp.primaryColor,
              foregroundColor: Colors.white,
            ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('activations')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Center(
              child: CircularProgressIndicator(color: AdminApp.primaryColor),
            );
          }

          final docs = snapshot.data!.docs;

          // CALCUL STATS
          int activeCount = 0;
          int expiredCount = 0;
          int availableCount = 0;
          final now = DateTime.now();

          for (var doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            final isUsed = data['isUsed'] ?? false;
            final isFrozen = data['isFrozen'] ?? false;
            final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

            if (!isUsed) {
              availableCount++;
            } else {
              bool isExpired = false;
              if (createdAt != null &&
                  now.isAfter(createdAt.add(const Duration(days: 365)))) {
                isExpired = true;
              }

              if (isExpired) {
                expiredCount++;
              } else if (!isFrozen) {
                activeCount++;
              }
            }
          }

          if (isDesktop) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: _buildCreateFormPanel()),
                Expanded(
                  flex: 6,
                  child: Column(
                    children: [
                      _buildStatsRow(activeCount, expiredCount, availableCount),
                      Expanded(child: _buildLicensesList(docs)),
                    ],
                  ),
                ),
              ],
            );
          } else {
            return Column(
              children: [
                _buildStatsRow(activeCount, expiredCount, availableCount),
                Expanded(child: _buildLicensesList(docs)),
              ],
            );
          }
        },
      ),
    );
  }

  // --- COMPOSANTS ---

  Widget _buildCreateFormPanel() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.shield, size: 50, color: AdminApp.primaryColor),
                const SizedBox(height: 20),
                const Text(
                  "Créer Licence",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 30),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: "Client (Nom)",
                    prefixIcon: Icon(Icons.business),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _codeController,
                  readOnly: true,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                  decoration: InputDecoration(
                    labelText: "Code",
                    filled: true,
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: _generateRandomCode,
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _createLicense,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AdminApp.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text("GÉNÉRER"),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatsRow(int active, int expired, int available) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          _buildStatCard(
            "Actives",
            "$active",
            Icons.check_circle,
            Colors.green,
          ),
          const SizedBox(width: 10),
          _buildStatCard(
            "Expirées",
            "$expired",
            Icons.timer_off,
            Colors.redAccent,
          ),
          const SizedBox(width: 10),
          _buildStatCard(
            "Disponibles",
            "$available",
            Icons.inventory_2,
            Colors.blue,
          ),
        ],
      ),
    );
  }

  Widget _buildLicensesList(List<QueryDocumentSnapshot> docs) {
    if (docs.isEmpty) return const Center(child: Text("Aucune licence."));

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: docs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final doc = docs[index];
        final data = doc.data() as Map<String, dynamic>;

        final isUsed = data['isUsed'] ?? false;
        final isFrozen = data['isFrozen'] ?? false;
        final linkedUserId = data['linkedUserId'] as String?;
        final userEmail = data['linkedUserEmail'] as String?;
        final pharmacyName = data['pharmacyName'] as String?; // Nom interne

        final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
        final now = DateTime.now();

        bool isExpired = false;
        if (createdAt != null &&
            now.isAfter(createdAt.add(const Duration(days: 365)))) {
          isExpired = true;
        }

        String statusLabel;
        Color color;
        IconData icon;

        if (isFrozen) {
          statusLabel = "GELÉE";
          color = Colors.grey;
          icon = Icons.pause_circle;
        } else if (isExpired && isUsed) {
          statusLabel = "EXPIRÉE";
          color = Colors.redAccent;
          icon = Icons.warning;
        } else if (isUsed) {
          statusLabel = "ACTIVE";
          color = Colors.green;
          icon = Icons.check_circle;
        } else {
          statusLabel = "DISPONIBLE";
          color = Colors.blue;
          icon = Icons.vpn_key;
        }

        return Card(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ExpansionTile(
            leading: CircleAvatar(
              backgroundColor: color.withOpacity(0.1),
              child: Icon(icon, color: color, size: 20),
            ),
            title: linkedUserId == null
                ? Text(
                    pharmacyName ?? "Inconnu",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  )
                : StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('settings')
                        .doc(linkedUserId)
                        .snapshots(),
                    builder: (context, snap) {
                      String name = pharmacyName ?? "Inconnu";
                      if (snap.hasData && snap.data!.exists) {
                        final d = snap.data!.data() as Map;
                        if (d['name'] != null) name = d['name'];
                      }
                      return Text(
                        name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isFrozen ? Colors.grey : Colors.black,
                        ),
                      );
                    },
                  ),
            subtitle: Text(
              data['code'] ?? "",
              style: const TextStyle(
                fontFamily: 'Courier',
                fontWeight: FontWeight.bold,
              ),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    // ✅ 1. STATUT (Icone + Libellé + Valeur collés)
                    _infoRow(
                      Icons.info_outline,
                      "Statut",
                      statusLabel,
                      color: color,
                    ),

                    // ✅ 2. EMAIL (Si dispo)
                    if (userEmail != null)
                      _infoRow(Icons.email_outlined, "Email", userEmail),

                    // ✅ 3. NOM INTERNE
                    _infoRow(
                      Icons.business,
                      "Nom interne",
                      pharmacyName ?? "-",
                    ),

                    // ✅ 4. DATE AVEC HEURE
                    if (createdAt != null)
                      _infoRow(
                        Icons.access_time,
                        "Créée le",
                        DateFormat('dd/MM/yyyy à HH:mm').format(createdAt),
                      ),

                    // ❌ Date expiration supprimée comme demandé
                    const SizedBox(height: 15),

                    // BOUTONS ACTIONS
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.copy, color: Colors.blue),
                          onPressed: () => Clipboard.setData(
                            ClipboardData(text: data['code']),
                          ),
                          tooltip: "Copier Code",
                        ),
                        IconButton(
                          icon: Icon(
                            isFrozen ? Icons.play_arrow : Icons.pause,
                            color: Colors.orange,
                          ),
                          onPressed: () => _toggleFreeze(doc.id, isFrozen),
                          tooltip: isFrozen ? "Débloquer" : "Geler",
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _confirmDelete(
                            context,
                            doc.id,
                            pharmacyName ?? "",
                          ),
                          tooltip: "Supprimer",
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ✅ WIDGET CORRIGÉ : ICONE + ALIGNEMENT GAUCHE
  Widget _infoRow(IconData icon, String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6), // Un peu plus d'espace
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start, // Tout aligné à gauche
        children: [
          Icon(icon, size: 18, color: Colors.grey[400]), // L'icône
          const SizedBox(width: 8),

          Text(
            "$label : ",
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),

          Flexible(
            // Permet au texte d'aller à la ligne si trop long
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: color ?? Colors.black87,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.2)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              title,
              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
              textAlign: TextAlign.center,
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _buildCreateFormPanel(),
      ),
    );
  }
}
