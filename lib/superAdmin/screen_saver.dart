import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:admin_pharmacie/main.dart';

class ScreensaverAdmin extends StatefulWidget {
  const ScreensaverAdmin({super.key});

  @override
  State<ScreensaverAdmin> createState() => _ScreensaverAdminState();
}

class _ScreensaverAdminState extends State<ScreensaverAdmin> {
  bool _isLoading = false;

  // --- NOUVEAU : Fonction pour gérer le temps global ---
  // --- VERSION MISE À JOUR : Gère la durée ET l'activation ---
  Future<void> _updateTimeoutSettings() async {
    int currentTimeout = 60;
    bool isEnabled = true; // Par défaut activé

    // 1. Récupérer les valeurs actuelles
    try {
      final doc = await FirebaseFirestore.instance
          .collection('config')
          .doc('general')
          .get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        if (data.containsKey('inactivityTimeout')) {
          currentTimeout = data['inactivityTimeout'];
        }
        if (data.containsKey('isScreensaverEnabled')) {
          isEnabled = data['isScreensaverEnabled'];
        }
      }
    } catch (_) {}

    final controller = TextEditingController(text: currentTimeout.toString());

    if (!mounted) return;

    // Utilisation d'un StatefulBuilder pour que le Switch se mette à jour DANS la dialog
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text("Paramètres de veille"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // --- LE TOGGLE ON/OFF ---
                SwitchListTile(
                  title: const Text("Activer l'écran de veille"),
                  subtitle: Text(isEnabled ? "Activé" : "Désactivé"),
                  value: isEnabled,
                  activeColor: AdminApp.primaryColor,
                  onChanged: (val) {
                    // On met à jour l'état local de la dialog
                    setStateDialog(() => isEnabled = val);
                  },
                ),
                const Divider(),
                const SizedBox(height: 10),
                const Text("Délai d'inactivité (secondes) :"),
                const SizedBox(height: 10),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  enabled: isEnabled, // On grise le champ si désactivé
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    suffixText: "sec",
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
                onPressed: () async {
                  // 1. Lecture de la valeur
                  final textVal = controller.text.trim();
                  final val = int.tryParse(textVal);

                  // 2. VALIDATION INTELLIGENTE
                  // On ne vérifie la validité du chiffre QUE si le mode veille est sur "Activé".
                  // Si c'est sur "Désactivé", on s'en fiche du chiffre, on veut juste sauvegarder le "false".
                  if (isEnabled) {
                    if (val == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            "Erreur : Veuillez entrer un nombre valide.",
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return; // Stop ici seulement si activé et invalide
                    }

                    if (val < 5) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            "Erreur : Le délai minimum est de 5 secondes.",
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return; // Stop ici seulement si activé et trop court
                    }
                  }

                  // 3. Préparation de la sauvegarde
                  try {
                    // Si le switch est désactivé et que le champ est vide/invalide,
                    // on utilise 60 par défaut pour avoir une donnée propre dans la base.
                    final int valueToSave = val ?? 60;

                    // 4. Envoi Firestore
                    await FirebaseFirestore.instance
                        .collection('config')
                        .doc('general')
                        .set({
                          'inactivityTimeout': valueToSave,
                          'isScreensaverEnabled': isEnabled,
                        }, SetOptions(merge: true));

                    if (mounted) {
                      Navigator.pop(ctx); // Ferme la fenêtre

                      // 5. Message clair selon l'état
                      String message;
                      if (isEnabled) {
                        message = "Sauvegardé : Activé ($valueToSave sec)";
                      } else {
                        message = "Sauvegardé : Mode veille désactivé";
                      }

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(message),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text("Erreur technique : $e"),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
                child: const Text("Enregistrer"),
              ),
            ],
          );
        },
      ),
    );
  }

  // ... (Le reste de tes fonctions _addNewSlide, _deleteSlide restent identiques) ...
  Future<void> _addNewSlide() async {
    // ... Ton code existant pour _addNewSlide ...
    // (Je ne le remets pas pour raccourcir, mais garde-le tel quel)
    final picker = ImagePicker();
    final XFile? picked = await picker.pickMedia();

    if (picked != null) {
      final String extension = picked.path.split('.').last.toLowerCase();
      final bool isVideo = ['mp4', 'mov', 'avi'].contains(extension);
      final String type = isVideo ? 'video' : 'image';
      final durationController = TextEditingController(text: "10");

      if (!isVideo) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Durée d'affichage (Image)"),
            content: TextField(
              controller: durationController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: "Secondes",
                suffixText: "sec",
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text("Annuler"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text("UPLOADER"),
              ),
            ],
          ),
        );
        if (confirm != true) return;
      }

      setState(() => _isLoading = true);

      try {
        final bytes = await picked.readAsBytes();
        final String uuid = const Uuid().v4();
        final ref = FirebaseStorage.instance.ref().child(
          'ads_visuals/$uuid.$extension',
        );
        final metadata = SettableMetadata(
          contentType: isVideo ? 'video/mp4' : 'image/jpeg',
        );
        await ref.putData(bytes, metadata);
        final url = await ref.getDownloadURL();

        await FirebaseFirestore.instance.collection('ads').add({
          'imageUrl': url,
          'type': type,
          'duration': int.tryParse(durationController.text) ?? 10,
          'createdAt': FieldValue.serverTimestamp(),
          'isActive': true,
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Média ajouté !"),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        print(e);
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteSlide(String docId, String imageUrl) async {
    try {
      await FirebaseFirestore.instance.collection('ads').doc(docId).delete();
      await FirebaseStorage.instance.refFromURL(imageUrl).delete();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminApp.scaffoldBg,
      appBar: AppBar(
        title: const Text(
          "Gestion Écran de Veille",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: AdminApp.primaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        centerTitle: true,
        actions: [
          // --- NOUVEAU : Bouton Paramètres ---
          IconButton(
            icon: const Icon(Icons.timelapse),
            tooltip: "Régler le temps d'inactivité",
            onPressed: _updateTimeoutSettings,
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoading ? null : _addNewSlide,
        label: const Text("Ajouter une Publicité"),
        icon: const Icon(Icons.add_photo_alternate),
        backgroundColor: AdminApp.primaryColor,
        foregroundColor: Colors.white,
      ),

      // ... Le body reste strictement identique à ton code précédent ...
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(color: AdminApp.primaryColor),
            )
          : StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('ads')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return Center(
                    child: CircularProgressIndicator(
                      color: AdminApp.primaryColor,
                    ),
                  );
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.tv_off,
                          size: 80,
                          color: AdminApp.primaryColor.withOpacity(0.3),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          "Aucune publicité active",
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(20),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 400,
                    childAspectRatio: 16 / 9,
                    crossAxisSpacing: 20,
                    mainAxisSpacing: 20,
                  ),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            data['imageUrl'],
                            fit: BoxFit.cover,
                            loadingBuilder: (ctx, child, loading) {
                              if (loading == null) return child;
                              return Center(
                                child: CircularProgressIndicator(
                                  color: AdminApp.primaryColor,
                                ),
                              );
                            },
                          ),
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Colors.black54],
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 15,
                            left: 15,
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.timer,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  "${data['duration']} secondes",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                                onPressed: () => _deleteSlide(
                                  docs[index].id,
                                  data['imageUrl'],
                                ),
                                tooltip: "Supprimer",
                              ),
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
