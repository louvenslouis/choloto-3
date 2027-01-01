# CHOLOTO

A new Flutter project.

## Getting Started

FlutterFlow projects are built to run on the Flutter _stable_ release.

## Heure Firebase et accès VIP

Au démarrage de l’application sur Android, iOS et le Web, `VipClock` lance le
renouvellement du jeton du membre connecté avant les écoutes Firestore. L’événement Auth
initial pour le même compte réutilise cette requête. Une connexion ultérieure
initialise aussi l’horloge. Les visiteurs anonymes ne la déclenchent pas.

Tous les contrôles VIP utilisent l’heure d’émission du nouveau jeton
(`getIdTokenResult(true)`, champ `issuedAtTime`) et le temps écoulé mesuré
par `Stopwatch`. La date du téléphone sert seulement à détecter une dérive
à la reprise. En cas de dérive ou d’échec, l’accès VIP attend une nouvelle
synchronisation réussie. L’application attend cette opération au maximum
deux secondes au démarrage.

Firebase fournit l’heure d’émission à la seconde près. Pour éviter de donner
brièvement accès à un profil gratuit créé avec `end_sub = serverTimestamp()`,
l’horloge retient la fin de cette seconde et compte le temps écoulé depuis
le début de la requête. L’accès peut donc prendre fin un peu avant l’échéance.
La marge maximale correspond à la durée de la requête augmentée d’une seconde.

L’horloge ne lit aucun document et ne nécessite aucun déploiement Firebase.
Les clients publiés conservent leurs règles, chemins et champs, dont
`/user/{uid}.end_sub`. Le contrôle local ne remplace pas les règles serveur.

## Déployer sur Cloudflare Pages

Cette application est une application Flutter Web. Le dossier à publier est
`build/web` après le build, et non pas la racine du dépôt.

### Déploiement manuel

Pour activer la pub récompensée de la Croix, définissez la variable
`CHOLOTO_CROIX_REWARDED_UNIT` dans le terminal avec le chemin complet de
l’unité Web Google Ad Manager. Si elle est vide, la Croix s’ouvre directement.
Depuis la racine du projet :

```bash
flutter pub get
flutter build web --release --base-href "/" \
  --dart-define="CHOLOTO_CROIX_REWARDED_UNIT=$CHOLOTO_CROIX_REWARDED_UNIT"
cp web/manifest.json build/web/
node tools/prepare_visual_cache.mjs build/web
```

La dernière commande attribue une version à chaque visuel, police et effet
Bingo du build Web d’après son contenu. Le navigateur conserve les fichiers
consultés entre deux visites et deux versions de l’application. Seuls les
fichiers nouveaux ou modifiés sont téléchargés à la demande. Les médias
Communauté ont leur [propre gestion des accès et de l’expiration](docs/community-media.md).

Dans Cloudflare Pages, envoyez ensuite le contenu de `build/web` avec Direct
Upload. Si le projet Pages est déjà créé, vous pouvez aussi utiliser :

```bash
npx wrangler pages deploy build/web --project-name NOM_DU_PROJET
```

### Déploiement automatique avec GitHub Actions

Le workflow `.github/workflows/deploy-cloudflare-pages.yml` construit Flutter
et publie automatiquement sur Cloudflare Pages à chaque push sur `main`. Ajoutez
ces secrets dans GitHub :

- `CLOUDFLARE_API_TOKEN`
- `CLOUDFLARE_ACCOUNT_ID`
- `CLOUDFLARE_PAGES_PROJECT_NAME`

Le token Cloudflare doit avoir les droits de déploiement Pages sur le compte.

Pour la Croix, le workflow lit `CHOLOTO_CROIX_REWARDED_UNIT` dans les
variables GitHub Actions du dépôt au moment de compiler.

Cloudflare Pages héberge le frontend. L’authentification, Firestore, Storage
et les Cloud Functions restent dans le projet Firebase `choloto-6aa5b` et
doivent être déployés séparément si leurs sources ont changé.
