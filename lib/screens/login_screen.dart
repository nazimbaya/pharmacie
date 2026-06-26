import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_svg/svg.dart';
import 'package:url_launcher/url_launcher.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLogin = true;
  bool _isLoading = false;

  final Color _brandColor = const Color(0xFF12177B);

  // 👇 FONCTION GÉNÉRIQUE POUR OUVRIR LES LIENS
  Future<void> _launchURL(String urlString) async {
    final Uri url = Uri.parse(urlString);
    try {
      if (!await launchUrl(url)) {
        throw 'Impossible d\'ouvrir $url';
      }
    } catch (e) {
      debugPrint("Erreur lors de l'ouverture du lien : $e");
    }
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Veuillez remplir tous les champs"),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (_isLogin) {
        // --- CONNEXION ---
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        // --- INSCRIPTION ---
        UserCredential userCredential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);

        if (userCredential.user != null) {
          await userCredential.user!.sendEmailVerification();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Compte créé ! Vérifiez vos emails."),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      }
    } on FirebaseAuthException catch (e) {
      // 👇 C'EST ICI QU'ON NETTOIE LE MESSAGE 👇
      String message = "Une erreur est survenue.";

      // On traduit les codes techniques en français simple
      switch (e.code) {
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential': // Nouveau code standard de Firebase
          message = "Email ou mot de passe incorrect.";
          break;
        case 'email-already-in-use':
          message = "Cet email est déjà utilisé.";
          break;
        case 'invalid-email':
          message = "Format d'email invalide.";
          break;
        case 'user-disabled':
          message = "Ce compte a été désactivé.";
          break;
        case 'too-many-requests':
          message = "Trop de tentatives. Réessayez plus tard.";
          break;
        default:
          message = "Erreur de connexion. Vérifiez vos informations.";
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating, // Plus joli visuellement
          ),
        );
      }
    } catch (e) {
      // Erreur autre que Firebase (ex: pas d'internet)
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Une erreur est survenue. Vérifiez votre connexion."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8F7),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // --- LOGO ---
              SizedBox(
                height: 120,
                width: 250,
                child: SvgPicture.asset(
                  'assets/logo.svg',
                  fit: BoxFit.contain,
                  errorBuilder: (c, e, s) => Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.local_pharmacy, color: _brandColor, size: 40),
                      Text(
                        "KapsulTech",
                        style: TextStyle(
                          color: _brandColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // DESCRIPTION APP
              Container(
                constraints: const BoxConstraints(maxWidth: 600),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  "Plateforme de gestion centralisée pour bornes interactives.\nAdministrez votre catalogue et vos utilisateurs.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 16,
                    height: 1.5,
                  ),
                ),
              ),

              const SizedBox(height: 40),

              // --- CARTE DE CONNEXION ---
              Container(
                width: 450,
                padding: const EdgeInsets.all(40),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.grey.shade200, width: 1.5),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _isLogin ? "Espace Administrateur" : "Création de compte",
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 30),

                    TextField(
                      controller: _emailController,
                      cursorColor: _brandColor,
                      decoration: const InputDecoration(
                        labelText: "Email",
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      cursorColor: _brandColor,
                      decoration: const InputDecoration(
                        labelText: "Mot de passe",
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 30),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _brandColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                _isLogin ? "SE CONNECTER" : "S'INSCRIRE",
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 15),
                    TextButton(
                      onPressed: () => setState(() => _isLogin = !_isLogin),
                      child: Text(
                        _isLogin ? "Créer un compte" : "Se connecter",
                        style: TextStyle(color: _brandColor),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),

              // FOOTER
              Column(
                children: [
                  Text(
                    "© 2026 KapsulTech Manager. Tous droits réservés.",
                    style: TextStyle(color: Colors.grey[500], fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 15,
                    runSpacing: 10,
                    children: [
                      InkWell(
                        onTap: () => _launchURL(
                          'https://kapsul.ka-cpm.com/privacy.html',
                        ),
                        child: Text(
                          "Politique de confidentialité",
                          style: TextStyle(
                            color: _brandColor,
                            fontSize: 12,
                            decoration: TextDecoration.underline,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        "|",
                        style: TextStyle(color: Colors.grey[400], fontSize: 12),
                      ),
                      InkWell(
                        onTap: () =>
                            _launchURL('https://kapsul.ka-cpm.com/terms.html'),
                        child: Text(
                          "Conditions d'utilisation",
                          style: TextStyle(
                            color: _brandColor,
                            fontSize: 12,
                            decoration: TextDecoration.underline,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
