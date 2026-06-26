import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ExcelService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Colonnes attendues dans l'Excel :
  // A: ID (Optionnel, sinon auto-généré)
  // B: NOM
  // C: PRIX
  // D: SPECIFICATION (Description)
  // E: CATEGORIE
  // F: PHOTO (L'URL de l'image)

  Future<int> importCatalog(Uint8List fileBytes) async {
    try {
      var excel = Excel.decodeBytes(fileBytes);
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("Non connecté");

      // On prend la première feuille du classeur
      final sheet = excel.tables[excel.tables.keys.first];

      // On prépare un "Batch" (envoi groupé)
      WriteBatch batch = _db.batch();
      int count = 0;
      int totalImported = 0;

      // On boucle sur les lignes (on saute la ligne 0 qui est l'en-tête)
      for (var i = 1; i < sheet!.rows.length; i++) {
        final row = sheet.rows[i];

        // Sécurité : si la ligne est vide ou n'a pas de nom, on passe
        if (row.isEmpty || row[1] == null) continue;

        // Lecture des colonnes (index 0 = A, 1 = B, etc.)
        // Note: La librairie Excel renvoie parfois des "Data?", il faut extraire la valeur
        String nom = row[1]?.value.toString() ?? "Sans nom";
        double prix = double.tryParse(row[2]?.value.toString() ?? "0") ?? 0.0;
        String spec = row[3]?.value.toString() ?? "";
        String cat = row[4]?.value.toString() ?? "Général";
        String photoUrl = row[5]?.value.toString() ?? "";

        // Création de la référence Firestore
        DocumentReference docRef = _db.collection('products').doc();

        batch.set(docRef, {
          'ownerId': user.uid, // Très important : Lier au pharmacien connecté
          'name': nom,
          'price': prix,
          'description': spec,
          'category': cat,
          'imageUrl': photoUrl, // Voir note importante plus bas
          'isAvailable': true,
          'createdAt': FieldValue.serverTimestamp(),
        });

        count++;
        totalImported++;

        // Firebase limite les batchs à 500 opérations.
        // Si on atteint 499, on envoie et on recommence un nouveau batch.
        if (count >= 499) {
          await batch.commit();
          batch = _db.batch();
          count = 0;
        }
      }

      // On envoie le reste
      if (count > 0) {
        await batch.commit();
      }

      return totalImported;
    } catch (e) {
      print("Erreur Import Excel: $e");
      rethrow;
    }
  }
}
