class Product {
  final String id;
  final bool isPromo;
  final double promoRate; // <--- Ce champ existe bien ici...
  final String ownerId;
  final String refCode;
  final String name;
  final String description;
  final String category;
  final double price;
  final String imageUrl;
  final bool isAvailable;

  Product({
    required this.id,
    this.isPromo = false,
    this.promoRate = 0.0, // ...et ici
    required this.ownerId,
    this.refCode = '',
    required this.name,
    required this.description,
    this.category = 'Divers',
    required this.price,
    required this.imageUrl,
    this.isAvailable = true,
  });

  // Convertir un document Firebase en objet Dart (Lecture)
  factory Product.fromMap(Map<String, dynamic> data, String documentId) {
    return Product(
      id: documentId,
      ownerId: data['ownerId'] ?? '',
      isPromo: data['isPromo'] ?? false,

      // 🔴 CORRECTION 1 : IL MANQUAIT CETTE LIGNE POUR LIRE LA VALEUR
      promoRate: (data['promoRate'] ?? 0).toDouble(),

      refCode: data['ref_code'] ?? '',
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      category: data['category'] ?? 'Divers',
      price: (data['price'] ?? 0.0).toDouble(),
      imageUrl: data['imageUrl'] ?? '',
      isAvailable: data['isAvailable'] ?? true,
    );
  }

  // Convertir un objet Dart en document Firebase (Écriture)
  Map<String, dynamic> toMap() {
    return {
      'ownerId': ownerId,
      'ref_code': refCode,
      'isPromo': isPromo,

      // 🔴 CORRECTION 2 : IL MANQUAIT CETTE LIGNE POUR SAUVEGARDER LA VALEUR
      'promoRate': promoRate,

      'name': name,
      'description': description,
      'category': category,
      'price': price,
      'imageUrl': imageUrl,
      'isAvailable': isAvailable,
    };
  }
}
