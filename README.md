# MobiFloat

Application Flutter connectée au backend Node mobile-agent. Les soldes, les transactions et les réglages d’opérateur affichés en session proviennent du serveur.

## Développement local et réseau local

Le backend NestJS conserve le port **3000** et écoute sur **0.0.0.0**. Démarrer le backend depuis `mobile-agent-backend` avec `npm run start:dev`, après les migrations et le seed habituels.

Depuis ce projet, installer les dépendances une fois avec `flutter pub get` (ou `flutter pub get --offline` si elles sont déjà en cache).

### Développement habituel

La configuration Android suit le SDK Flutter installé : Gradle **9.5.0**, Android Gradle Plugin **9.3.1**, Kotlin **2.4.20**, avec un JDK **17 ou 21**. Le premier build télécharge ces outils si nécessaire. Les options `android.builtInKotlin=false` et `android.newDsl=false` conservent la compatibilité avec la configuration des plugins existants.

```sh
flutter run -d chrome --web-hostname localhost --web-port 8080
flutter run -d emulator-5554
```

Remplacer l’identifiant d’émulateur par celui de `flutter devices`. Les commandes existantes avec `--dart-define=API_BASE_URL=http://localhost:3000/api` continuent de fonctionner : cet argument est un remplacement facultatif, jamais obligatoire pour le développement local.

### Découverte du backend

Au démarrage, avant de restaurer une session, l’application vérifie `GET /api/health` avec un délai de deux secondes par adresse. Les vérifications sont simultanées et le choix suit un ordre stable :

- PC : `localhost`, puis `testpc.local`, puis `10.0.2.2`.
- Android : `10.0.2.2`, puis `testpc.local`, puis `localhost`.
- Navigateur ouvert sur un nom `.local` ou une adresse IPv4 privée du PC (par exemple `http://192.168.1.75:8080`) : cet hôte est prioritaire. Le téléphone ne tente donc pas de joindre son propre `localhost` avant le PC.

Pour chaque hôte, les ports **3000 puis 8000** sont reconnus. Une réponse doit identifier `mobile-agent-backend` pour être acceptée. Une adresse explicitement fournie est vérifiée seule. Le navigateur HTTPS utilise son origine HTTPS ou une adresse HTTPS explicite, sans requêtes HTTP mixtes.

Le serveur retenu reste fixe jusqu’au redémarrage de l’application, y compris en cas de panne ou de déconnexion utilisateur. Aucun basculement automatique ne peut envoyer une transaction vers un autre serveur. Si aucun serveur ne répond, un message et le bouton **Réessayer** permettent de relancer la découverte. Les jetons et opérations en attente restent séparés par serveur et par compte. Le client API central expose `baseUrl`; il n’y a actuellement aucune connexion WebSocket.

### Servir le site depuis ce PC

Dans un second terminal, depuis `agentMobileMoney` :

```powershell
.\scripts\serve-lan.ps1
```

Le script construit une version Web autonome, puis la sert sur **0.0.0.0:8080**. Ouvrir **http://testpc.local:8080** sur les appareils du même réseau. Pour réutiliser une construction existante : `.\scripts\serve-lan.ps1 -SkipBuild`.

Équivalent manuel :

```sh
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run --no-pub
python -m http.server 8080 --bind 0.0.0.0 --directory build/web
```

Les ressources CanvasKit, les icônes et Roboto sont servies localement. L’export PDF existant est généré côté client et n’a pas besoin d’un CDN. Les dépendances et outils doivent être installés avant une utilisation sans Internet. Les fichiers Roboto non modifiés sont issus du SDK Flutter et accompagnés de leur licence Apache dans `assets/fonts/LICENSE.txt`.

Le CORS de développement autorise par défaut `http://localhost:8080`, `http://127.0.0.1:8080` et `http://testpc.local:8080`. Sans remplacement explicite, le backend autorise aussi les origines sur le port 8080 correspondant à ses propres adresses IPv4 privées et à son nom de machine. Un `CORS_ORIGINS` déjà défini remplace ces valeurs : lui ajouter l’origine LAN si nécessaire. La production conserve une liste d’origines explicite. La résolution mDNS et le pare-feu Windows sont à configurer séparément.

Sur **http://testpc.local**, WebCrypto n’est pas disponible : le jeton de session est conservé uniquement en mémoire. Un rechargement demande donc une nouvelle connexion. Les demandes de transaction en attente, sans mot de passe ni jeton, sont conservées localement pour reprendre le même identifiant de demande après reconnexion. Cette exception est limitée aux noms `.local`, à localhost et aux adresses IPv4 privées du réseau local en HTTP. Les sites HTTP publics n’y ont pas accès. HTTPS et les applications natives conservent le stockage sécurisé existant.

### APK Android : saisir l’adresse IP du PC

Pour votre APK de test sur le réseau local, construire depuis PowerShell :

```powershell
.\scripts\build-lan-apk.ps1
```

Le script choisit un JDK 17 ou 21 déjà installé, uniquement pour ce processus, puis construit l’APK sans modifier Java ni Flutter globalement. On peut préciser le JDK avec `-JavaHome "C:\chemin\vers\jdk-21"`. Le script affiche le chemin de l’APK généré.

À chaque démarrage de cet APK :

1. Connecter le PC et le téléphone au même réseau Wi-Fi.
2. Exécuter `ipconfig` sur le PC et relever **Adresse IPv4** de l’interface Wi-Fi (par exemple `192.168.1.75`).
3. Saisir cette adresse dans **Adresse IP du PC**. Le port est déjà `3000`; choisir `8000` seulement si le backend utilise ce port.
4. Appuyer sur **Vérifier et continuer**. L’application vérifie uniquement ce serveur via `/api/health`, sans recherche mDNS ni basculement vers une autre machine.
5. Après une réponse valide, la session de ce serveur est restaurée ou la page de connexion est affichée. En cas d’échec, le formulaire reste ouvert pour corriger l’adresse et réessayer.

La dernière adresse vérifiée est mémorisée pour préremplir le formulaire, mais chaque démarrage exige une confirmation. **Modifier l’adresse IP du serveur**, sur la page de connexion, permet de la changer. Un utilisateur connecté doit d’abord se déconnecter. Les jetons et demandes de transaction restent séparés par adresse de serveur; ils ne sont jamais transférés automatiquement vers une autre adresse. Si l’adresse change après une opération au résultat incertain, vérifier l’historique avant de la soumettre à nouveau.

Le développement habituel avec `flutter run` conserve la découverte automatique : `localhost` sur PC et `10.0.2.2` sur l’émulateur Android, sans saisie d’adresse IP ni configuration obligatoire. La page de saisie est réservée aux builds Android avec `LAN_TESTING=true`. Une adresse explicitement compilée via `API_BASE_URL` conserve également le démarrage direct. Le fonctionnement Web reste inchangé.

Le script active ensemble `-PlanTesting=true` et la définition Dart `LAN_TESTING=true`. Cela autorise le HTTP pour des IP variables uniquement dans cet APK LAN et active sa page de saisie. Les versions normales conservent la configuration réseau restreinte; une version de production doit utiliser une API HTTPS explicite et une signature de production. La signature debug existante du projet n’a pas été modifiée.

Commande Gradle équivalente, depuis le dossier `android` et avec JDK 17/21 :

```powershell
$lanDefine = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('LAN_TESTING=true'))
.\gradlew.bat :app:assembleRelease -PlanTesting=true "-Pdart-defines=$lanDefine" --no-daemon
```

L’APK possède la permission `INTERNET`. Le stockage sécurisé natif fonctionne sans Internet. Aucun réglage réseau Windows, Android, DNS ou mDNS n’est modifié par l’application.

## Parcours connectés

- Les quatre rôles du serveur ont leur propre tableau de bord. Un agent voit sa caisse et son float séparément, en CDF et en USD. Les agents recherchent les clients qu’ils ont créés et ceux de leur historique.
- Pour un dépôt, l’agent saisit le numéro du client et sélectionne le compte trouvé. Pour un retrait, le client saisit le numéro de l’agent. La recherche exige un numéro complet et ne renvoie qu’un destinataire du même opérateur, avec le rôle adapté à l’opération. Les formats national, local avec `0` et international avec indicatif sont acceptés. La devise est commune au portefeuille et aux espèces par défaut. Activer **Espèces dans une autre devise** pour une conversion, puis confirmer avec le mot de passe à six chiffres.
- Le client peut choisir **Transférer à un client** sur son tableau de bord. Le bouton utilisé détermine l’opération du formulaire. Il recherche le destinataire par numéro, choisit le montant et la devise, puis confirme avec son mot de passe. Les frais de transfert viennent des réglages de l’opérateur. Les transferts entre clients n’impliquent pas d’espèces et restent dans le même opérateur.
- Si le résultat d’une confirmation est incertain, rouvrir l’action et saisir à nouveau le mot de passe. Les détails de la demande et son identifiant sont conservés par compte et serveur. Le mot de passe de confirmation n’est pas enregistré. Le reçu affiche les montants calculés par le serveur.
- Un administrateur peut modifier le taux de son opérateur et réapprovisionner les réserves ou les soldes d’un agent. Le super administrateur choisit l’opérateur depuis son tableau de bord. En cas de résultat incertain pour un réapprovisionnement, vérifier d’abord l’activité côté serveur avant de soumettre une autre demande.
- Dans **Agents**, un administrateur gère les agents et les clients de son opérateur. La création de clients est ouverte aux agents et au super administrateur. Le super administrateur peut gérer ces comptes pour tous les opérateurs. La suppression exige un portefeuille vide et aucun historique ni compte dépendant.
- Dans **Clients**, un agent peut ajouter des clients et modifier les coordonnées de ceux qu’il a créés pour son opérateur.
- Les clients ne disposent pas de la page Rapport. Pour les agents et administrateurs, le PDF charge toutes les pages de transactions de la date sélectionnée et sépare les totaux par devise. Pour les rôles de gestion autorisés, il contient aussi les réapprovisionnements et rappels dans une section distincte.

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

Les frais de retrait et de transfert sont crédités à la balance électronique de l’opérateur, dans la devise de la transaction. La carte de balance électronique affiche **Frais encaissés (cumul)** séparément en CDF et USD. Ce cumul comprend les anciens frais réaffectés et décrit les revenus collectés, sans promettre que ces fonds sont encore disponibles après les mouvements de réserve.
