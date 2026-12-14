# Réserves AMO : prototype

Application de gestion des réserves pour l'assistance à maîtrise d'ouvrage :
saisie des réserves sur le terrain (OPR, réception, GPA), suivi de leur levée
par les entreprises, validation par l'AMO et édition du PV de réception.

![Captures](docs/captures.png)
![Plans](docs/captures-plans.png)

| Dossier | Contenu |
|---|---|
| `api/` | API REST Java 21 / Spring Boot 3.5, base H2, PDF avec OpenPDF |
| `app/` | Application Flutter (Android, iOS, Web) |

## Lancer avec Docker

```bash
docker compose up -d --build
```

L'application est sur http://localhost:8090 et l'API sur http://localhost:8080. Les données sont
conservées dans le volume `reserves-data` ; `docker compose down -v` repart d'une base de démo neuve.
Le premier build télécharge les images Maven et Flutter (plusieurs Go) et prend quelques minutes.

## Lancer l'API

```bash
cd api
mvn spring-boot:run
```

L'API écoute sur `http://localhost:8080`. Au premier démarrage, un jeu de démo est créé
(2 opérations, 5 entreprises, 16 réserves dans différents statuts, 3 plans d'étage avec réserves placées). La base est un fichier
H2 dans `api/data/` ; supprimer ce dossier pour repartir de zéro. Console H2 :
`http://localhost:8080/h2-console` (URL JDBC `jdbc:h2:file:./data/reserves`, utilisateur `sa`).

Tests : `mvn test`.

## Lancer l'application Flutter

```bash
cd app
flutter pub get
flutter run -d chrome                                          # Web
flutter run --dart-define=API_URL=http://10.0.2.2:8080         # émulateur Android
flutter run --dart-define=API_URL=http://<IP-du-poste>:8080    # téléphone sur le même Wi-Fi
```

Les manifestes Android et iOS autorisent déjà l'HTTP en clair et l'accès à l'appareil photo, pour les essais uniquement.

## Mode hors ligne (mobile)

Sur Android et iOS, l'application travaille sur une base SQLite locale ; le Web et le bureau restent en ligne
(même code, choix automatique ; `--dart-define=MODE=enligne` force le mode en ligne sur mobile).

- **Avant la visite** : ouvrir une opération la télécharge (données, plans, vignettes des photos). Elle est marquée « Hors ligne ».
- **Sur le terrain** : création, modification, changement de statut et photos fonctionnent sans réseau. Chaque saisie
  rejoint une file d'envoi ; l'icône nuage de la barre indique « N à synchroniser ». Les nouvelles réserves sont
  numérotées par le serveur à l'envoi (« Nouv. » en attendant).
- **Synchronisation** : automatique après chaque saisie, au retour du réseau, toutes les 2 minutes et au retour dans
  l'application ; ou bouton « Synchroniser maintenant ». Les envois sont idempotents (identifiants UUID générés sur
  l'appareil) : un renvoi après coupure ne crée pas de doublon.
- **Photos** : enregistrées dans le dossier de l'application, envoyées après la réserve, puis l'original est supprimé de
  l'appareil (la vignette est conservée). Le serveur génère une vignette (320 px) et une taille moyenne (1024 px) utilisée par le PV.
- **Conflits** : si la réserve a changé sur le serveur depuis la dernière synchronisation, l'envoi est refusé et l'écran
  Synchronisation propose « Garder la version du serveur » ou « Garder ma version ».
- **En ligne uniquement** : création d'opération, import de plans et PV.

Test de bout en bout (API lancée sur le port 8080 avec une base de démo) : `cd app && flutter test test/synchro_test.dart`.

## Écrans

1. **Mes opérations** : avancement et compteurs (non soldées, en retard, à valider).
2. **Tableau de bord** d'une opération : synthèse, dates de réception et de fin de GPA, avancement par lot et par entreprise. Chaque ligne ouvre la liste filtrée.
3. **Réserves** : recherche plein texte, filtres rapides et filtres détaillés (lot, entreprise, statut, phase, retard).
4. **Nouvelle réserve** : photo ou galerie en premier, description, localisation (bâtiment, niveau, logement, pièce), lot et entreprise (titulaire du lot par défaut), gravité, phase, échéance.
5. **Fiche réserve** : photos, actions du workflow, historique horodaté.
6. **Plans** : import d'un plan (image PNG ou JPEG) par bâtiment et niveau. Les réserves y apparaissent en épingles colorées selon leur statut. Toucher le plan crée une réserve à cet endroit ; le formulaire et la fiche réserve permettent aussi de placer ou de voir la réserve sur son plan.
7. **PV** : établissement d'un PV de réception (tous lots ou un lot) et ouverture du PDF. Une annexe photographique, désactivable, reprend pour chaque réserve un extrait de plan avec sa position et ses photos (constat puis levée).

## Workflow d'une réserve

```
OUVERTE ──prendre en charge──> EN_COURS ──déclarer levée──> LEVEE ──valider──> VALIDEE
   │                                                       │                  │
   └──────────────déclarer levée───────────────────────────┘ refuser (motif)  rouvrir
                                                            v
                                                         REFUSEE ──> EN_COURS / LEVEE
```

Une réserve est **en retard** si son échéance est passée et qu'elle n'est pas validée.
Un **PV de réception** reprend toutes les réserves non soldées des phases OPR et réception.

## API

| Méthode | Chemin | Rôle |
|---|---|---|
| GET/POST | `/api/operations` | Liste avec compteurs / création |
| GET/PUT | `/api/operations/{id}` | Détail / modification |
| GET | `/api/operations/{id}/tableau-de-bord` | Avancement par lot et par entreprise |
| GET/POST | `/api/operations/{id}/lots` | Lots de l'opération |
| GET/POST | `/api/entreprises` | Entreprises |
| GET | `/api/operations/{id}/reserves?lotId=&entrepriseId=&planId=&statut=&phase=&enRetard=&nonSoldees=&q=` | Liste filtrée |
| POST | `/api/operations/{id}/reserves` | Création |
| GET/PUT/DELETE | `/api/reserves/{id}` | Fiche (photos, historique) |
| POST | `/api/reserves/{id}/transitions` | `{action: DEMARRER\|LEVER\|VALIDER\|REFUSER\|ROUVRIR, auteur, commentaire}` |
| POST | `/api/reserves/{id}/photos` | Multipart `fichier`, `preuveLevee` |
| GET/DELETE | `/api/photos/{id}` | Image |
| GET/POST | `/api/operations/{id}/plans` | Plans de l'opération / import (multipart `fichier`, `nom`, `batiment`, `niveau`) |
| GET/DELETE | `/api/plans/{id}/image`, `/api/plans/{id}` | Image du plan / suppression |
| GET/POST | `/api/operations/{id}/pv` | PV de réception |
| GET | `/api/pv/{id}/pdf` | PDF du PV |
| GET | `/api/operations/{id}/donnees?depuis=` | Hors ligne : données complètes, ou modifiées/supprimées depuis une date |
| POST | `/api/synchro` | Hors ligne : envoi par lot (`CREER`, `MODIFIER`, `TRANSITION`, `SUPPRIMER`), idempotent, détection des conflits par version |
| GET | `/api/photos/{id}?taille=vignette\|moyen` | Photo réduite |

## Limites du prototype

Pas d'authentification ni de rôles, synchronisation en arrière-plan uniquement quand l'application est ouverte (pas de tâche système), photos stockées en base plutôt que dans un stockage objet (MinIO/S3) (l'auteur des actions est « AMO »),
photos stockées en base, plans au format image uniquement (pas de PDF ni de DWG), pas de notifications aux entreprises.
