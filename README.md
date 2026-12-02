# MobiFloat

Interface Flutter de gestion d’un point de vente mobile money. L’application utilise des données locales et des paramètres de démonstration. Elle est préparée pour Android et le Web.

## Lancer avec Flutter

Installer Flutter 3.32 ou une version plus récente, puis ouvrir un terminal dans ce dossier.

```sh
flutter pub get
flutter run -d chrome
```

Pour Android, connecter un appareil ou démarrer un émulateur, puis exécuter `flutter devices` et `flutter run -d ID_APPAREIL`.

| Rôle | Identifiant | Mot de passe | Droits de démonstration |
| --- | --- | --- | --- |
| Administrateur | admin | demo123 | Ajouter, consulter, modifier, annuler et exporter |
| Agent | agent | demo123 | Ajouter, consulter, modifier et exporter |

## Essayer les fonctionnalités

- Depuis le tableau de bord, ajouter un dépôt ou un retrait avec une référence unique.
- Dans **Transactions**, rechercher par référence ou montant, filtrer par opérateur et type et toucher une ligne pour afficher ses détails ou la modifier. La suppression est réservée au compte administrateur.
- Dans **Rapport**, sélectionner la journée et saisir la **Clôture de caisse**. Le PDF inclut le solde attendu, les espèces comptées, l’écart éventuel et la note saisie.
- Dans **Historique**, ouvrir une correction pour consulter son auteur, sa date, son motif et les valeurs concernées. Les transactions annulées restent visibles dans cet historique.
- Les transactions sont conservées dans le stockage local de l’application ou du navigateur. Pour conserver ce stockage entre lancements avec Chrome, utiliser le même port via `flutter run -d chrome --web-port 8080`.

Les dépôts font baisser le montant électronique et monter la caisse. Les retraits ont l’effet inverse. L’application recalcule les soldes après chaque changement et contrôle les soldes à chaque opération dans l’ordre du journal. Les taux d’exemple sont de 0,8 % pour M-Pesa, 1 % pour Airtel Money et 0,9 % pour Orange Money. La commission est estimée à l’opération puis arrondie au franc et affichée séparément de la caisse.

L’authentification et les droits sont simulés côté Flutter. Les taux, soldes d’ouverture, comptes et transactions fournis servent à la démonstration.
