import 'package:admin_pharmacie/add_product_screen.dart';
import 'package:admin_pharmacie/screens/help_screen.dart';
import 'package:admin_pharmacie/screens/import_screen.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_svg/svg.dart';
import 'package:intl/intl.dart';

import 'package:admin_pharmacie/main.dart';
import 'package:admin_pharmacie/models/product.dart';
import 'package:admin_pharmacie/screens/settings_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Pour la recherche
  String _searchQuery = "";
  final TextEditingController _searchController = TextEditingController();

  // Filtres actifs
  bool _filterOnlyPromos = false;
  String? _selectedCategoryFilter; // ✨ NOUVEAU : Filtre par catégorie

  // Gestion de la sélection
  final Set<String> _selectedIds = {};
  bool get _isSelectionMode => _selectedIds.isNotEmpty;

  get GoogleFonts => null;

  // --- 1. LOGIQUES EXISTANTES & AMÉLIORÉES ---

  // ✨ NOUVEAU : Logique intelligente pour la promo
  Future<void> _handlePromoToggle(Product product, bool newValue) async {
    // Si on DÉSACTIVE la promo
    if (!newValue) {
      await _updateProductPromo(product.id, false, 0);
      return;
    }

    // Si on ACTIVE la promo -> On demande le taux
    final rateController = TextEditingController();

    // Si le produit avait déjà un taux enregistré, on le pré-remplit
    if (product.promoRate > 0) {
      rateController.text = product.promoRate.toStringAsFixed(0);
    }

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Appliquer une promotion"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Quel pourcentage de remise souhaitez-vous appliquer ?"),
            const SizedBox(height: 20),
            TextField(
              controller: rateController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: InputDecoration(
                labelText: "Pourcentage",
                suffixText: "%",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx), // Annuler
            child: const Text("Annuler"),
          ),
          ElevatedButton(
            onPressed: () {
              final rate = double.tryParse(rateController.text) ?? 0;
              if (rate > 0 && rate < 100) {
                _updateProductPromo(product.id, true, rate);
                Navigator.pop(ctx);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Veuillez entrer un taux valide (1-99)"),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text(
              "Valider la Promo",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _updateProductPromo(
    String docId,
    bool isPromo,
    double rate,
  ) async {
    try {
      await FirebaseFirestore.instance.collection('products').doc(docId).update(
        {
          'isPromo': isPromo,
          'promoRate': isPromo ? rate : 0, // Remise à 0 si désactivé
        },
      );
    } catch (e) {
      print("Erreur update promo: $e");
    }
  }

  Future<void> _updateProductAvailability(
    String docId,
    bool isAvailable,
  ) async {
    try {
      await FirebaseFirestore.instance.collection('products').doc(docId).update(
        {'isAvailable': isAvailable},
      );
    } catch (e) {
      print("Erreur update availability: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Erreur lors de la mise à jour")),
      );
    }
  }

  // ✨ NOUVEAU : Afficher le sélecteur de catégories
  void _showCategoryPicker(Set<String> categories) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final list = categories.toList()..sort();
        return Container(
          padding: const EdgeInsets.all(20),
          height: 400,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Filtrer par Rayon",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),
              Expanded(
                child: ListView.builder(
                  itemCount: list.length + 1,
                  itemBuilder: (c, i) {
                    if (i == 0) {
                      return ListTile(
                        leading: const Icon(Icons.grid_view),
                        title: const Text("Tous les rayons"),
                        selected: _selectedCategoryFilter == null,
                        selectedColor: AdminApp.primaryColor,
                        onTap: () {
                          setState(() => _selectedCategoryFilter = null);
                          Navigator.pop(ctx);
                        },
                      );
                    }
                    final cat = list[i - 1];
                    return ListTile(
                      leading: const Icon(Icons.label_outline),
                      title: Text(cat),
                      selected: _selectedCategoryFilter == cat,
                      selectedColor: AdminApp.primaryColor,
                      onTap: () {
                        setState(() => _selectedCategoryFilter = cat);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _toggleSelection(String productId) {
    setState(() {
      if (_selectedIds.contains(productId)) {
        _selectedIds.remove(productId);
      } else {
        _selectedIds.add(productId);
      }
    });
  }

  void _selectAll(List<QueryDocumentSnapshot> docs) {
    setState(() {
      if (_selectedIds.length == docs.length) {
        _selectedIds.clear();
      } else {
        _selectedIds.addAll(docs.map((d) => d.id));
      }
    });
  }

  Future<void> _deleteSelectedProducts() async {
    if (_selectedIds.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Confirmation"),
        content: Text(
          "Supprimer définitivement ${_selectedIds.length} produits ?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Non"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text(
              "Oui, Supprimer",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _searchController.clear());

    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final id in _selectedIds) {
        batch.delete(FirebaseFirestore.instance.collection('products').doc(id));
      }
      await batch.commit();

      if (mounted) {
        setState(() => _selectedIds.clear());
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Suppression effectuée.")));
      }
    } catch (e) {
      print(e);
    }
  }

  void _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
  }

  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white, // Fond blanc pur
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 30,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. LOGO
            SvgPicture.asset('assets/logo.svg', height: 45),

            const SizedBox(height: 25),

            // 2. TITRE & VERSION
            const Text(
              "Kapsul Tech Manager",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "Version 1.0.2 (Build 2026)",
              style: TextStyle(fontSize: 13, color: Colors.grey[500]),
            ),

            const SizedBox(height: 30),

            // 3. DÉVELOPPEUR
            const Text(
              "Développé avec ❤️ par",
              style: TextStyle(fontSize: 14, color: Colors.black54),
            ),
            const SizedBox(height: 8),

            // 4. LIEN CLIQUABLE
            InkWell(
              onTap: () => launchUrl(
                Uri.parse('https://pharmakode.dz'),
                mode: LaunchMode.externalApplication,
              ),
              borderRadius: BorderRadius.circular(5),
              child: Padding(
                padding: const EdgeInsets.all(5.0),
                child: Text(
                  "Pharmakode",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900, // Bien gras
                    color: AdminApp.primaryColor,
                    // Petit soulignement subtil
                    decoration: TextDecoration.underline,
                    decorationColor: AdminApp.primaryColor.withOpacity(0.3),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),

            // 5. COPYRIGHT
            Text(
              "Tous droits réservés.",
              style: TextStyle(fontSize: 11, color: Colors.grey[400]),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center, // Bouton centré
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              foregroundColor: Colors.grey[600], // Couleur discrète
            ),
            child: const Text("Fermer"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AdminApp.scaffoldBg,
      appBar: _isSelectionMode
          ? _buildSelectionAppBar()
          : _buildNormalAppBar(context),
      floatingActionButton: _isSelectionMode
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddProductScreen()),
              ),
              label: const Text(
                "Nouveau Produit",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              icon: const Icon(Icons.add, color: Colors.white),
              backgroundColor: AdminApp.primaryColor,
            ),
      body: Column(
        children: [
          if (!_isSelectionMode)
            Container(
              height: 20,
              decoration: BoxDecoration(
                color: AdminApp.primaryColor,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: "Rechercher...",
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                filled: true,
                fillColor: Colors.white,
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = "");
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('products')
                  .where('ownerId', isEqualTo: user.uid)
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return Text("Erreur: ${snapshot.error}");
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(
                      color: AdminApp.primaryColor,
                    ),
                  );
                }

                final allDocs = snapshot.data?.docs ?? [];

                // Récupération des catégories uniques pour le filtre
                final Set<String> categories = allDocs.map((d) {
                  final data = d.data() as Map<String, dynamic>;
                  return (data['category'] ?? 'Autre').toString();
                }).toSet();

                // Calculs Stats
                final totalProducts = allDocs.length;
                final totalPromos = allDocs
                    .where((d) => (d.data() as Map)['isPromo'] == true)
                    .length;
                final totalCategories = categories.length;

                // Filtrage Principal
                final filteredDocs = allDocs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final name = (data['name'] ?? "").toString().toLowerCase();
                  final ref = (data['ref_code'] ?? "").toString().toLowerCase();
                  final category = (data['category'] ?? "")
                      .toString(); // On garde la casse originale pour la comparaison exacte
                  final isPromo = data['isPromo'] == true;
                  final query = _searchQuery.toLowerCase();

                  bool matchesSearch =
                      name.contains(query) || ref.contains(query);
                  bool matchesPromoFilter = !_filterOnlyPromos || isPromo;

                  // ✨ NOUVEAU : Filtre catégorie
                  bool matchesCategory =
                      _selectedCategoryFilter == null ||
                      category == _selectedCategoryFilter;

                  return matchesSearch && matchesPromoFilter && matchesCategory;
                }).toList();

                return Column(
                  children: [
                    if (!_isSelectionMode)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Row(
                          children: [
                            _buildStatCard(
                              "Catalogue",
                              totalProducts.toString(),
                              Icons.inventory_2_outlined,
                              Colors.blue,
                              isActive:
                                  !_filterOnlyPromos &&
                                  _selectedCategoryFilter == null,
                              onTap: () => setState(() {
                                _filterOnlyPromos = false;
                                _selectedCategoryFilter = null;
                              }),
                            ),
                            const SizedBox(width: 12),
                            _buildStatCard(
                              "Promos",
                              totalPromos.toString(),
                              Icons.local_offer_outlined,
                              Colors.orange,
                              isActive: _filterOnlyPromos,
                              onTap: () {
                                if (totalPromos > 0) {
                                  setState(() {
                                    _filterOnlyPromos = true;
                                    _selectedCategoryFilter = null;
                                  });
                                }
                              },
                            ),
                            const SizedBox(width: 12),
                            // ✨ NOUVEAU : Rayon Cliquable
                            _buildStatCard(
                              "Rayons",
                              totalCategories.toString(),
                              Icons.category_outlined,
                              Colors.purple,
                              isActive: _selectedCategoryFilter != null,
                              isClickable: true,
                              onTap: () => _showCategoryPicker(categories),
                            ),
                          ],
                        ),
                      ),

                    // Indicateurs Filtres Actifs
                    if ((_filterOnlyPromos ||
                            _selectedCategoryFilter != null) &&
                        !_isSelectionMode)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            if (_filterOnlyPromos)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Chip(
                                  label: const Text("Promo"),
                                  onDeleted: () =>
                                      setState(() => _filterOnlyPromos = false),
                                  backgroundColor: Colors.orange[50],
                                  labelStyle: TextStyle(
                                    color: Colors.orange[800],
                                  ),
                                  deleteIconColor: Colors.orange[800],
                                ),
                              ),
                            if (_selectedCategoryFilter != null)
                              Chip(
                                label: Text("Rayon: $_selectedCategoryFilter"),
                                onDeleted: () => setState(
                                  () => _selectedCategoryFilter = null,
                                ),
                                backgroundColor: Colors.purple[50],
                                labelStyle: TextStyle(
                                  color: Colors.purple[800],
                                ),
                                deleteIconColor: Colors.purple[800],
                              ),
                          ],
                        ),
                      ),

                    if (_isSelectionMode)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "${_selectedIds.length} éléments sélectionnés",
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => _selectAll(filteredDocs),
                              icon: Icon(
                                _selectedIds.length == filteredDocs.length
                                    ? Icons.check_box
                                    : Icons.check_box_outline_blank,
                              ),
                              label: Text(
                                _selectedIds.length == filteredDocs.length
                                    ? "Tout désélectionner"
                                    : "Tout sélectionner",
                              ),
                            ),
                          ],
                        ),
                      ),

                    Expanded(
                      child: filteredDocs.isEmpty
                          ? _buildEmptyState()
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                              itemCount: filteredDocs.length,
                              itemBuilder: (context, index) {
                                final doc = filteredDocs[index];
                                final product = Product.fromMap(
                                  doc.data() as Map<String, dynamic>,
                                  doc.id,
                                );
                                return _buildProductCard(context, product);
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ⚡️ 2. MODIFICATION DE L'APPBAR
  PreferredSizeWidget _buildNormalAppBar(BuildContext context) {
    return AppBar(
      // Remplacement du Text par SvgPicture.asset
      title: SvgPicture.asset(
        'assets/logo-long.svg',
        height:
            200, // Ajustez la hauteur selon votre logo (généralement entre 28 et 40)
        // Ce filtre force le logo à être BLANC pour contraster avec le fond
        // Retirez cette ligne si votre logo a déjà ses propres couleurs et que vous voulez les garder
      ),
      centerTitle: false, // Alignement à gauche (ou true pour centrer)
      backgroundColor: AdminApp.primaryColor,
      elevation: 0,
      actions: [
        IconButton(
          icon: const Icon(Icons.cloud_upload_outlined, color: Colors.white),
          tooltip: "Import Catalogue",
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const BulkImportScreen()),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.settings_outlined, color: Colors.white),
          tooltip: "Paramètres",
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          ),
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: Colors.white),
          onSelected: (value) {
            switch (value) {
              case 'help':
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HelpScreen()),
                );
                break;
              case 'about':
                _showAboutDialog(context);
                break;
              case 'logout':
                _logout(context);
                break;
            }
          },
          itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
            const PopupMenuItem<String>(
              value: 'help',
              child: ListTile(
                leading: Icon(Icons.help_outline),
                title: Text('Aide & FAQ'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem<String>(
              value: 'about',
              child: ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('À propos'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem<String>(
              value: 'logout',
              child: ListTile(
                leading: Icon(Icons.logout, color: Colors.red),
                title: Text(
                  'Se déconnecter',
                  style: TextStyle(color: Colors.red),
                ),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
        const SizedBox(width: 10),
      ],
    );
  }

  PreferredSizeWidget _buildSelectionAppBar() {
    return AppBar(
      title: Text(
        "${_selectedIds.length} sélectionné(s)",
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      backgroundColor: Colors.redAccent,
      leading: IconButton(
        icon: const Icon(Icons.close, color: Colors.white),
        onPressed: () => setState(() => _selectedIds.clear()),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.delete, color: Colors.white),
          onPressed: _deleteSelectedProducts,
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color, {
    bool isActive = false,
    bool isClickable = true,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: isClickable ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color: isActive ? color : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: isActive
                    ? color.withOpacity(0.4)
                    : Colors.grey.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
            border: isActive
                ? null
                : Border.all(color: Colors.grey.withOpacity(0.1)),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isActive
                      ? Colors.white.withOpacity(0.2)
                      : color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: isActive ? Colors.white : color,
                  size: 22,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                  color: isActive ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: isActive
                      ? Colors.white.withOpacity(0.9)
                      : Colors.grey[600],
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 60, color: Colors.grey[300]),
          const SizedBox(height: 10),
          Text(
            _searchQuery.isEmpty ? "Aucun produit." : "Aucun résultat.",
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildProductCard(BuildContext context, Product product) {
    final priceFormat = NumberFormat("#,###", "fr_DZ");
    final isSelected = _selectedIds.contains(product.id);

    // On suppose que ton modèle Product a un champ isAvailable (par défaut true si null)
    // Si tu n'as pas encore mis à jour le modèle, remplace product.isAvailable par :
    // (product.toMap()['isAvailable'] ?? true)
    final bool isAvailable = product.isAvailable;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        // Si non dispo, fond légèrement grisé
        color: isSelected
            ? Colors.red[50]
            : (isAvailable ? Colors.white : Colors.grey[100]),
        borderRadius: BorderRadius.circular(16),
        border: isSelected ? Border.all(color: Colors.red, width: 2) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            if (_isSelectionMode) {
              _toggleSelection(product.id);
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddProductScreen(productToEdit: product),
                ),
              );
            }
          },
          onLongPress: () => _toggleSelection(product.id),
          child: Padding(
            padding: const EdgeInsets.all(12),
            // Opacité réduite si le produit n'est pas disponible
            child: Opacity(
              opacity: isAvailable ? 1.0 : 0.6,
              child: Row(
                children: [
                  if (_isSelectionMode)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Icon(
                        isSelected
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        color: isSelected ? Colors.red : Colors.grey,
                      ),
                    ),
                  // --- IMAGE ---
                  Hero(
                    tag: product.id,
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F2F5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: product.imageUrl.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: product.imageUrl,
                                fit: BoxFit.cover,
                                errorWidget: (c, u, e) => const Icon(
                                  Icons.broken_image,
                                  color: Colors.grey,
                                ),
                              )
                            : Icon(
                                Icons.medication,
                                color: AdminApp.primaryColor.withOpacity(0.5),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),

                  // --- INFOS TEXTE ---
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            decoration: isAvailable
                                ? TextDecoration.none
                                : TextDecoration
                                      .lineThrough, // Barré si non dispo
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          "${product.category} • ${product.refCode}",
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          "${priceFormat.format(product.price)} DA",
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AdminApp.primaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // --- ACTIONS (SWITCHES) ---
                  if (!_isSelectionMode)
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // 1. Switch DISPONIBILITÉ (Vert)
                        SizedBox(
                          height: 30,
                          child: Row(
                            children: [
                              Text(
                                "Dispo",
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isAvailable
                                      ? Colors.green
                                      : Colors.grey,
                                ),
                              ),
                              Transform.scale(
                                scale: 0.7,
                                child: Switch(
                                  value: isAvailable,
                                  activeThumbColor: Colors.green,
                                  inactiveThumbColor: Colors.grey,
                                  inactiveTrackColor: Colors.grey[300],
                                  onChanged: (val) =>
                                      _updateProductAvailability(
                                        product.id,
                                        val,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // 2. Switch PROMO (Rouge)
                        SizedBox(
                          height: 30,
                          child: Row(
                            children: [
                              if (product.isPromo)
                                Text(
                                  "-${product.promoRate.toStringAsFixed(0)}%",
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                )
                              else
                                const Text(
                                  "Promo",
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey,
                                  ),
                                ),

                              Transform.scale(
                                scale: 0.7,
                                child: Switch(
                                  value: product.isPromo,
                                  activeThumbColor: Colors.red,
                                  inactiveTrackColor: Colors.red[100],
                                  onChanged: (val) =>
                                      _handlePromoToggle(product, val),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
