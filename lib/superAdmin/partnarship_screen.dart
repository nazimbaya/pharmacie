import 'package:admin_pharmacie/main.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PartnershipsScreen extends StatefulWidget {
  const PartnershipsScreen({super.key});

  @override
  State<PartnershipsScreen> createState() => _PartnershipsScreenState();
}

class _PartnershipsScreenState extends State<PartnershipsScreen> {
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  bool _isLoading = false;

  // AJOUTER UN PARTENARIAT
  Future<void> _addPartnership() async {
    if (_categoryController.text.isEmpty || _urlController.text.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      // On utilise le nom de la catégorie comme ID pour éviter les doublons
      // et on met tout en majuscule pour faciliter la recherche côté borne
      String docId = _categoryController.text.trim().toUpperCase();

      await FirebaseFirestore.instance
          .collection('category_branding')
          .doc(docId)
          .set({
            'category': docId,
            'logoUrl': _urlController.text.trim(),
            'updatedAt': FieldValue.serverTimestamp(),
          });

      if (mounted) {
        Navigator.pop(context); // Ferme le dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Partenariat ajouté !"),
            backgroundColor: Colors.green,
          ),
        );
        _categoryController.clear();
        _urlController.clear();
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Erreur: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // SUPPRIMER UN PARTENARIAT
  Future<void> _deletePartnership(String docId) async {
    await FirebaseFirestore.instance
        .collection('category_branding')
        .doc(docId)
        .delete();
  }

  // BOITE DE DIALOGUE D'AJOUT
  void _showAddDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Ajouter une marque"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _categoryController,
              decoration: const InputDecoration(
                labelText: "Nom exact de la Catégorie",
                hintText: "Ex: BÉBÉ, DERMO...",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _urlController,
              decoration: const InputDecoration(
                labelText: "URL du Logo (Image)",
                hintText: "https://...",
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Annuler"),
          ),
          ElevatedButton(
            onPressed: _addPartnership,
            style: ElevatedButton.styleFrom(
              backgroundColor: AdminApp.primaryColor,
              foregroundColor: Colors.white,
            ),
            child: const Text("SAUVEGARDER"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Gestion des Marques & Logos"),
        backgroundColor: AdminApp.primaryColor, // Une couleur distincte
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        label: const Text("Ajouter Logo"),
        icon: const Icon(Icons.add_photo_alternate),
        backgroundColor: AdminApp.primaryColor,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('category_branding')
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());

          final docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(
                    Icons.broken_image_outlined,
                    size: 60,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 10),
                  Text("Aucun logo de marque configuré."),
                ],
              ),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.all(20),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 300,
              childAspectRatio: 3 / 2,
              crossAxisSpacing: 20,
              mainAxisSpacing: 20,
            ),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              return Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Stack(
                  children: [
                    // L'IMAGE
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.all(
                          40.0,
                        ), // Padding pour que le logo respire
                        child: Image.network(
                          data['logoUrl'] ?? '',
                          fit: BoxFit.contain,
                          errorBuilder: (c, o, s) =>
                              const Icon(Icons.error, color: Colors.red),
                        ),
                      ),
                    ),
                    // LE NOM DE LA CATEGORIE (Badge)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          data['category'],
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    // LE BOUTON SUPPRIMER
                    Positioned(
                      top: 5,
                      right: 5,
                      child: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _deletePartnership(docs[index].id),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
