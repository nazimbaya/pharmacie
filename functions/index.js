const functions = require('firebase-functions');
const admin = require('firebase-admin');
const cors = require('cors')({ origin: true });

admin.initializeApp();

exports.deleteUserAccount = functions.https.onRequest((req, res) => {
    // On enveloppe tout dans le CORS pour gérer les origines
    cors(req, res, async () => {

        // ---------------------------------------------------------
        // 1. LAISSER PASSER L'ÉCLAIREUR (Le fix est ici !)
        // ---------------------------------------------------------
        if (req.method === 'OPTIONS') {
            // Le navigateur demande "J'ai le droit d'envoyer un token ?"
            // On répond : "Oui, vas-y !"
            res.set('Access-Control-Allow-Methods', 'POST');
            res.set('Access-Control-Allow-Headers', 'Authorization');
            return res.status(204).send(''); // 204 = No Content (OK)
        }

        // ---------------------------------------------------------
        // 2. VÉRIFICATION DE SÉCURITÉ (Pour la vraie requête)
        // ---------------------------------------------------------

        // On vérifie que c'est bien du POST
        if (req.method !== 'POST') {
            return res.status(405).send('Méthode non autorisée');
        }

        // On vérifie le Token
        const authHeader = req.headers.authorization;
        if (!authHeader || !authHeader.startsWith('Bearer ')) {
            console.error("⛔️ Refus : Aucun token fourni.");
            return res.status(401).send({ error: 'Non authentifié' });
        }

        const idToken = authHeader.split('Bearer ')[1];

        try {
            const decodedToken = await admin.auth().verifyIdToken(idToken);
            const email = decodedToken.email;

            // On vérifie que c'est le Super Admin
            if (email !== 'contact@pharmakode.dz') {
                console.error("⛔️ Refus : Mauvais email (", email, ")");
                return res.status(403).send({ error: 'Interdit : Vous n\'êtes pas Admin.' });
            }

            // ---------------------------------------------------------
            // 3. SUPPRESSION DU COMPTE
            // ---------------------------------------------------------
            const body = req.body || {};
            const targetUid = body.uid || (body.data && body.data.uid);

            if (!targetUid) {
                return res.status(400).send({ error: 'UID manquant' });
            }

            await admin.auth().deleteUser(targetUid);
            console.log("✅ SUCCÈS : Utilisateur supprimé par", email);
            return res.status(200).send({ success: true });

        } catch (error) {
            console.error("❌ Erreur :", error);
            return res.status(500).send({ error: error.message });
        }
    });
});