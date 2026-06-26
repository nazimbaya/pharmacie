import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:admin_pharmacie/main.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class BulkImportScreen extends StatefulWidget {
  const BulkImportScreen({super.key});

  @override
  State<BulkImportScreen> createState() => _BulkImportScreenState();
}

class _BulkImportScreenState extends State<BulkImportScreen> {
  // Données fichiers
  PlatformFile? _excelFile;
  List<PlatformFile>? _imageFiles;

  // État de l'interface
  bool _isUploading = false;
  double _progress = 0.0;
  String _statusMessage = "En attente de fichiers...";
  final List<String> _logs = []; // Console de logs

  // --- FONCTION DE COMPRESSION ---
  Future<Uint8List> _compressImage(Uint8List list) async {
    var result = await FlutterImageCompress.compressWithList(
      list,
      minHeight: 1080, // Full HD : excellente qualité sur mobile
      minWidth: 1080,
      quality: 70, // 70 en WebP équivaut à ~85-90 en JPEG (très propre)
      format: CompressFormat.webp, // Le format magique pour le stockage
    );
    return result;
  }

  // --- FONCTIONS UTILITAIRES MANQUANTES (CORRECTION) ---

  // 1. Pour nettoyer les noms et assurer le matching (ex: " 1 " devient "1")
  String _normalize(String input) {
    return input.toLowerCase().trim().replaceAll(' ', '');
  }

  // 2. Pour lire les booléens Excel (Vrai/Faux/True/1)
  bool _parseBool(var value) {
    if (value == null) return false;
    String v = value.toString().toUpperCase().trim();
    return v == 'TRUE' || v == '1' || v == 'YES' || v == 'VRAI';
  }

  // --- 1. SÉLECTION FICHIER EXCEL ---
  Future<void> _pickExcel() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
      );

      if (result != null) {
        setState(() {
          _excelFile = result.files.first;
          _logs.add("✅ Fichier Excel chargé : ${_excelFile!.name}");
          _statusMessage = "Excel chargé. Sélectionnez les images.";
        });
      }
    } catch (e) {
      _logs.add("❌ Erreur sélection Excel : $e");
    }
  }

  // --- 2. SÉLECTION DES IMAGES ---
  Future<void> _pickImages() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: true,
        withData: true,
      );

      if (result != null) {
        setState(() {
          _imageFiles = result.files;
          _logs.add("✅ ${result.files.length} images chargées en mémoire.");
          _statusMessage = "Prêt à lancer l'importation.";
        });
      }
    } catch (e) {
      _logs.add("❌ Erreur sélection Images : $e");
    }
  }

  // --- 3. TRAITEMENT ET UPLOAD (MATCHING PAR REF CODE) ---
  Future<void> _startImport() async {
    if (_excelFile == null) return;

    if (_imageFiles == null || _imageFiles!.isEmpty) {
      setState(() => _logs.add("⚠️ ATTENTION : Aucune image sélectionnée !"));
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Erreur: Non connecté")));
      return;
    }

    setState(() {
      _isUploading = true;
      _progress = 0.0;
      _logs.clear();
      _logs.add("🚀 Démarrage (Matching par RefCode)...");
    });

    try {
      var bytes = _excelFile!.bytes;
      var excel = Excel.decodeBytes(bytes!);

      if (excel.tables.isEmpty) throw "Excel vide";
      String table = excel.tables.keys.first;
      var rows = excel.tables[table]!.rows;

      int totalRows = rows.length - 1;
      int processed = 0;

      // --- 1. INDEXATION DES IMAGES ---
      Map<String, PlatformFile> imageMap = {};
      if (_imageFiles != null) {
        for (var file in _imageFiles!) {
          String nameWithoutExt = file.name;
          if (file.name.contains('.')) {
            nameWithoutExt = file.name.substring(0, file.name.lastIndexOf('.'));
          }
          String key = _normalize(nameWithoutExt);
          imageMap[key] = file;

          if (imageMap.length <= 3) {
            _logs.add("🔍 Fichier détecté: '${file.name}' -> Clé: '$key'");
          }
        }
        _logs.add("✅ ${imageMap.length} images prêtes.");
      }

      for (int i = 1; i < rows.length; i++) {
        var row = rows[i];

        // --- CORRECTION ANTI-FANTÔME ---
        // 1. On vérifie si la ligne est vide ou null
        if (row.isEmpty) continue;

        // 2. On récupère le RefCode (Col 0) et le Nom (Col 1) TOUT DE SUITE
        String refCode = _getCellValue(row[0]);
        String name = _getCellValue(row[1]);

        // 3. LA SÉCURITÉ ABSOLUE :
        // Si le RefCode ET le Nom sont vides, c'est une ligne vide inutile -> ON ZAPPE
        if (refCode.isEmpty && name.isEmpty) continue;

        double price =
            double.tryParse(_getCellValue(row[2], defaultValue: "0")) ?? 0.0;
        String description = _getCellValue(row[3]);
        String category = _getCellValue(row[4], defaultValue: "Divers");
        bool isPromo = _parseBool(_getCellValue(row[5]));
        bool isAvailable = _parseBool(_getCellValue(row[6]));

        String finalImageUrl = "";

        // --- 3. MATCHING (Via REF CODE) ---
        String targetKey = _normalize(refCode);

        if (imageMap.containsKey(targetKey)) {
          try {
            PlatformFile matchingImage = imageMap[targetKey]!;
            _logs.add("📸 Upload image pour Ref $refCode ($name)");

            // Compression
            Uint8List dataToUpload = matchingImage.bytes!;
            try {
              dataToUpload = await _compressImage(matchingImage.bytes!);
            } catch (e) {
              print("Erreur compress: $e");
            }

            // Upload
            String safeFileName =
                "${DateTime.now().millisecondsSinceEpoch}_${_normalize(name)}.webp";
            final storageRef = FirebaseStorage.instance.ref().child(
              'products/${user.uid}/$safeFileName',
            );

            await storageRef.putData(
              dataToUpload,
              SettableMetadata(contentType: 'image/webp'),
            );
            finalImageUrl = await storageRef.getDownloadURL();
          } catch (e) {
            _logs.add("⚠️ Erreur upload Ref $refCode: $e");
          }
        } else {
          if (processed < 5) {
            _logs.add("❌ Pas d'image pour Ref '$refCode' (Produit: $name)");
          }
        }

        // --- 4. FIRESTORE ---
        await FirebaseFirestore.instance.collection('products').add({
          'ownerId': user.uid,
          'refCode': refCode,
          'name': name,
          'category': category,
          'price': price,
          'description': description,
          'imageUrl': finalImageUrl,
          'isAvailable': isAvailable,
          'isPromo': isPromo,
          'createdAt': FieldValue.serverTimestamp(),
          'searchKeywords': _generateKeywords(name),
        });

        processed++;
        setState(() {
          _progress = processed / totalRows;
          _statusMessage = "Traitement : $processed / $totalRows";
        });

        if (processed % 5 == 0) {
          await Future.delayed(const Duration(milliseconds: 10));
        }
      }

      _logs.add("🏁 TERMINÉ ! $processed produits importés.");
    } catch (e) {
      _logs.add("❌ ERREUR : $e");
      print(e);
    } finally {
      setState(() {
        _isUploading = false;
        _statusMessage = "Opération terminée.";
      });
    }
  }

  // Utilitaire pour lire les cellules Excel proprement
  String _getCellValue(Data? cell, {String defaultValue = ""}) {
    if (cell == null || cell.value == null) return defaultValue;
    return cell.value.toString().trim();
  }

  // Utilitaire mots-clés recherche
  List<String> _generateKeywords(String name) {
    List<String> keywords = [];
    String current = "";
    for (int i = 0; i < name.length; i++) {
      current += name[i].toLowerCase();
      keywords.add(current);
    }
    return keywords;
  }

  @override
  Widget build(BuildContext context) {
    final bool isWideScreen = MediaQuery.of(context).size.width > 900;

    return Scaffold(
      backgroundColor: AdminApp.scaffoldBg,
      appBar: AppBar(
        title: const Text(
          "Import Catalogue (Excel + Images)",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: AdminApp.primaryColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: isWideScreen
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 4, child: _buildControlsCard()),
                  const SizedBox(width: 20),
                  Expanded(flex: 6, child: _buildLogsCard()),
                ],
              )
            : Column(
                children: [
                  _buildControlsCard(),
                  const SizedBox(height: 20),
                  Expanded(child: _buildLogsCard()),
                ],
              ),
      ),
    );
  }

  Widget _buildControlsCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "Configuration",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AdminApp.primaryColor,
              ),
            ),
            const SizedBox(height: 20),

            _buildStepTile(
              icon: Icons.table_chart,
              title: "1. Fichier Excel (.xlsx)",
              subtitle: _excelFile?.name ?? "Aucun fichier choisi",
              onTap: _isUploading ? null : _pickExcel,
              isDone: _excelFile != null,
            ),

            const SizedBox(height: 15),

            _buildStepTile(
              icon: Icons.photo_library,
              title: "2. Images des produits",
              subtitle: _imageFiles == null
                  ? "Aucune image choisie"
                  : "${_imageFiles!.length} images chargées",
              onTap: _isUploading ? null : _pickImages,
              isDone: _imageFiles != null,
            ),

            const SizedBox(height: 30),

            if (_isUploading) ...[
              Text(
                _statusMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: _progress,
                backgroundColor: AdminApp.scaffoldBg,
                color: AdminApp.primaryColor,
                minHeight: 10,
                borderRadius: BorderRadius.circular(5),
              ),
            ] else
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: (_excelFile != null) ? _startImport : null,
                  icon: const Icon(Icons.cloud_upload),
                  label: const Text(
                    "LANCER L'IMPORTATION",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AdminApp.primaryColor,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey[300],
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 10),
            if (!_isUploading)
              const Text(
                "Assurez-vous que les noms des images correspondent au RefCode (Col A). Ex: '1.jpg' pour Ref '1'.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogsCard() {
    return Card(
      elevation: 4,
      color: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.terminal, color: Colors.white70),
                SizedBox(width: 10),
                Text(
                  "Journal d'opérations",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(color: Colors.white24, height: 20),
            Expanded(
              child: _logs.isEmpty
                  ? Center(
                      child: Text(
                        "En attente...",
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _logs.length,
                      reverse: true,
                      itemBuilder: (context, index) {
                        final logIndex = _logs.length - 1 - index;
                        final log = _logs[logIndex];
                        Color logColor = Colors.greenAccent;
                        if (log.startsWith("⚠️")) {
                          logColor = Colors.orangeAccent;
                        }
                        if (log.startsWith("❌")) logColor = Colors.redAccent;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            "> $log",
                            style: TextStyle(
                              color: logColor,
                              fontFamily: 'Courier',
                              fontSize: 13,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
    required bool isDone,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AdminApp.scaffoldBg,
        borderRadius: BorderRadius.circular(12),
        // CORRECTION ICI : Border.all au lieu de BoxBorder.all
        border: BoxBorder.all(
          color: isDone ? AdminApp.primaryColor : Colors.grey.shade300,
          width: isDone ? 2 : 1,
        ),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isDone
                ? AdminApp.primaryColor.withOpacity(0.1)
                : Colors.grey[200],
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: isDone ? AdminApp.primaryColor : Colors.grey,
          ),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: isDone
            ? Icon(Icons.check_circle, color: AdminApp.primaryColor)
            : const Icon(Icons.chevron_right),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
