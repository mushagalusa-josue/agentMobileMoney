# MobiFloat

Application Flutter connectée au backend Node mobile-agent. Les soldes, les transactions et les réglages d’opérateur affichés en session proviennent du serveur.

## Lancer le projet

Démarrer le backend, sa base PostgreSQL et ses données de démonstration en suivant le README du dépôt `mobile-agent-backend`. L’API locale répond sur le port 3000 et utilise le préfixe `/api`. Depuis ce projet Flutter :

```sh
flutter pub get
```

### Edge ou Chrome sur le port 8080

```sh
flutter run -d chrome --web-hostname localhost --web-port 8080 --dart-define=API_BASE_URL=http://localhost:3000/api
```

Sous Windows, si le chemin du SDK contient un espace et que Flutter échoue sur le hook `objective_c`, utiliser le chemin court du SDK depuis PowerShell. Cette commande ouvre Edge directement :

```powershell
$flutterPath = (Get-Command flutter).Source
$shortFlutter = (New-Object -ComObject Scripting.FileSystemObject).GetFile($flutterPath).ShortPath
& $shortFlutter run -d edge --web-hostname localhost --web-port 8080 --dart-define=API_BASE_URL=http://localhost:3000/api
```

Le backend ne configure pas CORS par défaut. Pour cette commande, activer CORS dans le bootstrap NestJS avant `app.listen`, uniquement avec l’origine de développement exacte :

```ts
app.enableCors({
  origin: 'http://localhost:8080',
  methods: ['GET', 'POST', 'PATCH', 'OPTIONS'],
  allowedHeaders: ['Authorization', 'Content-Type'],
});
```

Autre possibilité : servir la version Web et relayer `/api` depuis un même serveur sur `http://localhost:8080`. Dans ce cas, construire avec `flutter build web --dart-define=API_BASE_URL=http://localhost:8080/api`, servir `build/web` à la racine et faire suivre `/api/*` vers `http://localhost:3000/api/*` en conservant le chemin et l’en-tête `Authorization`. Utiliser une origine HTTPS pour le déploiement Web et une API HTTPS. Le stockage sécurisé Web nécessite HTTPS ou localhost.

### Émulateur Android

```sh
flutter devices
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:3000/api
```

Remplacer `emulator-5554` par l’identifiant affiché. `10.0.2.2` désigne la machine hôte. Android 6.0 (API 23) ou plus récent est requis. Le HTTP local est activé dans le manifeste de développement. Pour une version distribuée, utiliser une API HTTPS.

## Parcours connectés

- Les quatre rôles du serveur ont leur propre tableau de bord. Un agent voit sa caisse et son float séparément, en CDF et en USD. Le compte affiche son UUID, que le titulaire peut transmettre par le parcours autorisé. Les agents n’ont pas accès à une recherche globale de clients.
- Un agent effectue un dépôt vers un client de son opérateur. Un client initie un retrait depuis son propre compte vers un agent. Rechercher le destinataire par nom dans l’historique ou, pour une première opération, utiliser l’identifiant partagé. La devise est commune au portefeuille et aux espèces par défaut. Activer **Espèces dans une autre devise** pour une conversion, puis confirmer avec le mot de passe à six chiffres.
- Si le résultat d’une confirmation est incertain, rouvrir l’action et saisir à nouveau le mot de passe. Les détails de la demande et son identifiant sont conservés par compte et serveur. Le mot de passe de confirmation n’est pas enregistré. Le reçu affiche les montants calculés par le serveur.
- Un administrateur peut modifier le taux de son opérateur et réapprovisionner les réserves ou les soldes d’un agent. Le super administrateur choisit l’opérateur depuis son tableau de bord. En cas de résultat incertain pour un réapprovisionnement, vérifier d’abord l’activité côté serveur avant de soumettre une autre demande.
- Dans **Agents**, un administrateur gère les agents et les clients de son opérateur. La création de clients est ouverte aux agents et au super administrateur. Le super administrateur peut gérer ces comptes pour tous les opérateurs. La suppression exige un portefeuille vide et aucun historique ni compte dépendant.
- Dans **Clients**, un agent peut ajouter des clients et modifier les coordonnées de ceux qu’il a créés pour son opérateur.
- Le PDF charge toutes les pages de transactions de la date sélectionnée et sépare les totaux par devise. Pour les rôles de gestion autorisés, il contient aussi les réapprovisionnements et rappels dans une section distincte.

## Vérifier

```sh
flutter analyze
flutter test
```

Si le SDK Windows est installé dans un chemin contenant des espaces et que `flutter test` échoue lors de la compilation du hook `objective_c`, lancer les tests avec le chemin court du SDK disponible sur la machine :

```powershell
$flutterPath = (Get-Command flutter).Source
$shortFlutter = (New-Object -ComObject Scripting.FileSystemObject).GetFile($flutterPath).ShortPath
& $shortFlutter test
```
