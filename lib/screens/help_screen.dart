import 'package:flutter/material.dart';
import 'package:admin_pharmacie/main.dart'; // Pour AdminApp.primaryColor & scaffoldBg

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminApp.scaffoldBg,
      appBar: AppBar(
        title: const Text(
          "Centre d'Aide",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        centerTitle: true,
        backgroundColor: AdminApp.primaryColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- 1. EN-TÊTE ---
            const Text(
              "Questions Fréquentes",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 15),

            // --- 2. LISTE DES FAQ (Adaptée au Pharmacien uniquement) ---
            _buildFaqItem(
              question: "Comment importer mon catalogue Excel ?",
              answer:
                  "Utilisez l'icône (☁️) en haut du tableau de bord. \n\n"
                  "1. Préparez un fichier Excel avec en colonne A le 'RefCode' et colonne B le 'Nom'.\n"
                  "2. Préparez vos images nommées exactement comme le RefCode (ex: '1.jpg' pour le produit réf '1').\n"
                  "3. Sélectionnez l'Excel puis toutes les images en même temps.",
            ),

            _buildFaqItem(
              question: "Comment changer le logo de la borne ?",
              answer:
                  "Allez dans le menu Paramètres (⚙️). Cliquez sur l'icône du logo actuel pour en télécharger un nouveau. L'image sera automatiquement compressée pour la borne.",
            ),

            _buildFaqItem(
              question: "Comment mettre un produit en Promo ?",
              answer:
                  "Sur la liste des produits, activez simplement l'interrupteur (Switch) à droite du produit. Une étiquette 'PROMO' apparaîtra instantanément sur la borne.",
            ),

            _buildFaqItem(
              question: "Comment supprimer plusieurs produits ?",
              answer:
                  "Faites un appui long sur un produit pour activer le mode 'Sélection'. Cochez ensuite tous les produits désirés et cliquez sur la corbeille en haut.",
            ),

            const SizedBox(height: 30),

            // --- 3. SECTION CONTACT ---
            const Text(
              "Support Technique",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 15),

            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(
                  color: AdminApp.primaryColor.withOpacity(0.1),
                ),
              ),
              child: Column(
                children: [
                  const Text(
                    "Vous rencontrez un problème technique ou vous avez besoin d'une assistance personnalisée ?",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  // 👇 Mets tes vraies infos ici
                  _buildContactRow(
                    Icons.phone,
                    "05 50 00 00 00",
                    "Appeler le support",
                  ),
                  const Divider(),
                  _buildContactRow(
                    Icons.email,
                    "contact@pharmakode.dz",
                    "Envoyer un email",
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),
            Center(
              child: Text(
                "Pharmakode Manager v1.0.2",
                style: TextStyle(color: Colors.grey[400], fontSize: 12),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildFaqItem({required String question, required String answer}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Theme(
        data: ThemeData().copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AdminApp.primaryColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.help_outline,
              color: AdminApp.primaryColor,
              size: 20,
            ),
          ),
          title: Text(
            question,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Colors.black87,
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(
              answer,
              style: const TextStyle(
                color: Colors.black54,
                height: 1.5,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactRow(IconData icon, String text, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AdminApp.primaryColor),
          ),
          const SizedBox(width: 15),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              SelectableText(
                // Permet de copier le numéro/email
                text,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
