import 'package:admin_pharmacie/main.dart';
import 'package:admin_pharmacie/models/product.dart';
import 'package:flutter/foundation.dart'; // Pour kIsWeb
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';

class AddProductScreen extends StatefulWidget {
  final Product? productToEdit;

  const AddProductScreen({super.key, this.productToEdit});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();

  // Contrôleurs
  final TextEditingController _refController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _specController = TextEditingController();
  final TextEditingController _catController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _promoRateController = TextEditingController();

  bool _isPromo = false;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();

    _urlController.addListener(() {
      setState(() {});
    });

    if (widget.productToEdit != null) {
      final p = widget.productToEdit!;
      _refController.text = p.refCode;
      _nameController.text = p.name;
      _priceController.text = p.price.toStringAsFixed(0);
      _specController.text = p.description;
      _catController.text = p.category;
      _urlController.text = p.imageUrl;

      _isPromo = p.isPromo;

      // 🔴 CORRECTION ICI : On récupère le vrai taux, pas "20" en dur
      _promoRateController.text = p.isPromo
          ? p.promoRate.toStringAsFixed(0)
          : "";
    }
  }

  Future<Uint8List> _compressImage(Uint8List list) async {
    var result = await FlutterImageCompress.compressWithList(
      list,
      minHeight: 1080,
      minWidth: 1080,
      quality: 70,
      format: CompressFormat.webp, // Le format économique
    );
    return result;
  }

  Future<void> _takePhotoAndGetUrl() async {
    final picker = ImagePicker();

    // 1. On récupère l'image brute (qualité max au départ)
    final XFile? picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked != null) {
      setState(() => _isUploading = true);

      try {
        // 2. Lecture et Compression
        Uint8List imageBytes = await picked.readAsBytes();
        Uint8List compressedBytes = await _compressImage(
          imageBytes,
        ); // <--- MAGIE

        final user = FirebaseAuth.instance.currentUser;
        if (user == null) return;

        // 3. Nom en .webp
        final String fileName = "${const Uuid().v4()}.webp"; // <--- EXTENSION

        final Reference ref = FirebaseStorage.instance
            .ref()
            .child('products')
            .child(user.uid)
            .child(fileName);

        final metadata = SettableMetadata(
          contentType: 'image/webp', // <--- TYPE MIME
          customMetadata: {'original_path': picked.path},
        );

        // 4. Envoi universel (Web & Mobile) via putData
        await ref.putData(compressedBytes, metadata);

        final String downloadUrl = await ref.getDownloadURL();

        if (mounted) {
          setState(() {
            _urlController.text = downloadUrl;
            _isUploading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Image optimisée et ajoutée !"),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isUploading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Erreur upload: $e"),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isUploading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final productData = {
        'ownerId': user.uid,
        'ref_code': _refController.text.trim(),
        'name': _nameController.text.trim(),
        'price': double.parse(_priceController.text),
        'description': _specController.text.trim(),
        'category': _catController.text.trim(),
        'imageUrl': _urlController.text.trim(),
        'isPromo': _isPromo,
        'promoRate': _isPromo
            ? double.tryParse(_promoRateController.text.replaceAll(',', '.')) ??
                  0.0
            : 0.0,
        'isAvailable': true,
        if (widget.productToEdit == null)
          'createdAt': FieldValue.serverTimestamp(),
      };

      if (widget.productToEdit == null) {
        await FirebaseFirestore.instance
            .collection('products')
            .add(productData);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Produit créé !"),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        await FirebaseFirestore.instance
            .collection('products')
            .doc(widget.productToEdit!.id)
            .update(productData);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Produit modifié !"),
              backgroundColor: Colors.green,
            ),
          );
        }
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur: $e"), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  // --- WIDGET HELPER POUR LES CHAMPS INPUT (Style Uniforme) ---
  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType type = TextInputType.text,
    String? suffix,
    int lines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: type,
      maxLines: lines,
      validator: validator,
      cursorColor: AdminApp.primaryColor, // Curseur Vert
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.grey[600]),
        hintText: "Entrez $label",
        suffixText: suffix,
        prefixIcon: Icon(icon, color: AdminApp.primaryColor), // Icône Verte
        filled: true,
        fillColor: Colors.grey[50], // Fond très léger
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: AdminApp.primaryColor,
            width: 2,
          ), // Bordure Verte au focus
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.productToEdit != null;

    return Scaffold(
      backgroundColor: AdminApp.scaffoldBg, // Fond global gris clair
      appBar: AppBar(
        title: Text(
          isEdit ? "Modifier le produit" : "Ajouter au stock",
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AdminApp.primaryColor, // AppBar Verte
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 600,
            ), // Empêche d'être trop large sur PC
            child: Card(
              elevation: 4,
              shadowColor: Colors.black12,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(25),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Titre Section
                      Text(
                        "Informations Générales",
                        style: TextStyle(
                          color: Colors.grey[800],
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // NOM DU PRODUIT
                      _buildInputField(
                        controller: _nameController,
                        label: "Nom du médicament",
                        icon: Icons.medication,
                        validator: (v) => v!.isEmpty ? "Nom requis" : null,
                      ),
                      const SizedBox(height: 15),

                      // REF & CATEGORIE (Sur une ligne)
                      Row(
                        children: [
                          Expanded(
                            child: _buildInputField(
                              controller: _refController,
                              label: "Référence",
                              icon: Icons.qr_code,
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: _buildInputField(
                              controller: _catController,
                              label: "Catégorie",
                              icon: Icons.category,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),

                      // PRIX
                      _buildInputField(
                        controller: _priceController,
                        label: "Prix de vente",
                        icon: Icons.attach_money,
                        type: TextInputType.number,
                        suffix: "DA",
                        validator: (v) => v!.isEmpty ? "Prix requis" : null,
                      ),
                      const SizedBox(height: 15),

                      // DESCRIPTION
                      _buildInputField(
                        controller: _specController,
                        label: "Description (Optionnel)",
                        icon: Icons.description,
                        lines: 3,
                      ),

                      const SizedBox(height: 30),
                      const Divider(),
                      const SizedBox(height: 20),

                      Text(
                        "Visuel du produit",
                        style: TextStyle(
                          color: Colors.grey[800],
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 15),

                      // ZONE IMAGE
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // APERÇU CARRÉ
                          Container(
                            width: 100,
                            height: 100,
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: _urlController.text.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(15),
                                    child: Image.network(
                                      _urlController.text,
                                      fit: BoxFit.cover,
                                      errorBuilder: (c, e, s) => Icon(
                                        Icons.broken_image,
                                        color: Colors.grey[400],
                                      ),
                                    ),
                                  )
                                : Icon(
                                    Icons.add_a_photo,
                                    color: Colors.grey[400],
                                    size: 40,
                                  ),
                          ),
                          const SizedBox(width: 15),

                          // URL & BOUTON
                          Expanded(
                            child: Column(
                              children: [
                                _buildInputField(
                                  controller: _urlController,
                                  label: "URL de l'image",
                                  icon: Icons.link,
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: _takePhotoAndGetUrl,
                                    icon: const Icon(Icons.camera_alt),
                                    label: const Text(
                                      "Scanner / Prendre photo",
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AdminApp.primaryColor,
                                      side: BorderSide(
                                        color: AdminApp.primaryColor,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // SWITCH PROMO & TAUX
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _isPromo ? Colors.red[50] : Colors.grey[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _isPromo
                                ? Colors.red[200]!
                                : Colors.grey[300]!,
                          ),
                        ),
                        child: Column(
                          children: [
                            SwitchListTile(
                              title: Text(
                                "Mettre en Promotion",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _isPromo
                                      ? Colors.red[700]
                                      : Colors.black87,
                                ),
                              ),
                              subtitle: const Text(
                                "Active la remise sur la borne.",
                              ),
                              activeThumbColor: Colors.red,
                              value: _isPromo,
                              onChanged: (val) =>
                                  setState(() => _isPromo = val),
                            ),

                            // ✨ NOUVEAU : Le champ apparaît si _isPromo est vrai
                            if (_isPromo) ...[
                              const Divider(color: Colors.red),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  const Icon(Icons.percent, color: Colors.red),
                                  const SizedBox(width: 15),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _promoRateController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      cursorColor: Colors.red,
                                      decoration: InputDecoration(
                                        labelText:
                                            "Pourcentage de remise (ex: 20)",
                                        labelStyle: TextStyle(
                                          color: Colors.red[300],
                                        ),
                                        suffixText: "%",
                                        suffixStyle: const TextStyle(
                                          color: Colors.red,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          borderSide: BorderSide.none,
                                        ),
                                        filled: true,
                                        fillColor: Colors.white,
                                      ),
                                      // Validation spécifique
                                      validator: (v) {
                                        if (_isPromo &&
                                            (v == null || v.isEmpty)) {
                                          return "Taux requis";
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 40),

                      // BOUTON VALIDATION
                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          onPressed: _isUploading ? null : _saveProduct,
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                AdminApp.primaryColor, // COULEUR DE TON THEME
                            foregroundColor: Colors.white,
                            elevation: 5,
                            shadowColor: AdminApp.primaryColor.withOpacity(0.4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          child: _isUploading
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : Text(
                                  isEdit
                                      ? "SAUVEGARDER LES MODIFICATIONS"
                                      : "AJOUTER LE PRODUIT",
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
