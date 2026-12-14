/// URL de l'API. Surcharger au lancement :
///   flutter run --dart-define=API_URL=http://10.0.2.2:8080   (émulateur Android)
///   flutter run --dart-define=API_URL=http://192.168.1.20:8080 (téléphone sur le même réseau)
const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8080');

/// Nom affiché dans l'historique des réserves (pas d'authentification dans le prototype).
const utilisateurCourant = 'AMO';

/// Mode des données : « auto » (hors ligne sur mobile, en ligne sur le Web) ou « enligne » pour forcer l'API.
///   flutter run --dart-define=MODE=enligne
const modeDonnees = String.fromEnvironment('MODE', defaultValue: 'auto');
