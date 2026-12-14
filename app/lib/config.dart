/// URL de l'API. Surcharger au lancement :
///   flutter run --dart-define=API_URL=http://10.0.2.2:8080   (émulateur Android)
///   flutter run --dart-define=API_URL=http://192.168.1.20:8080 (téléphone sur le même réseau)
const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8080');

/// Nom affiché dans l'historique des réserves (pas d'authentification dans le prototype).
const utilisateurCourant = 'AMO';
