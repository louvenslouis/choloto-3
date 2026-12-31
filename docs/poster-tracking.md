# Partages et attribution

Le paramètre `ref` est fixe pour un même compte CHOLOTO sur tous ses appareils
et dans les quatre parcours de partage. Il ne contient ni UID brut ni nom.
Pour un invité, le code dépend du navigateur ou de l’installation. Un transfert
du même lien conserve l’auteur initial. Partager de nouveau depuis CHOLOTO
utilise le code de la personne qui effectue cette nouvelle action.

| Source | Destination |
| --- | --- |
| Bingo | `/home?bingoId=…&ticket=…&ref=…` ouvre la publication active et le ticket sélectionné. Le premier ticket est implicite, les suivants sont indexés à partir de zéro. |
| Croix de la chance | `/croix?croixId=…&ref=…` ouvre la Croix publiée. Si elle est archivée, la consultation reste réservée aux VIP. |
| Tirages | `/resultats?drawId=…&ref=…` cible le tirage exact depuis l’accueil et la liste des résultats. |
| Communauté | `/community?story=…&ref=…` ouvre le statut s’il est encore disponible. Le partage reste limité au lien. |

Le partage d’un visuel joint l’URL au JPEG. En cas de téléchargement Web,
l’action « Copier le lien » permet de la joindre séparément. Un JPEG transféré
seul ne contient aucun identifiant de suivi.

## Mesures

- **Partages uniques** retient une seule tentative par auteur, source,
  publication et ticket sur la période. Les anciens liens sans identifiant de
  publication restent distincts par UUID. Un partage lancé ne prouve pas sa
  livraison au destinataire.
- **Clics uniques** compte une fois chaque compte par contenu de l’auteur,
  même sur plusieurs installations. Un appareil partagé compte au plus un
  clic par contenu. Une installation sans compte identifié
  compte une fois. Dès qu’un compte est associé à sa visite du même contenu,
  l’installation ne compte plus comme visiteur invité supplémentaire.
- **Chiffres bruts** affiche les tentatives et les ouvertures enregistrées,
  sans modifier le classement. Le client regroupe les réouvertures immédiates
  du même lien pendant 30 secondes. Les répétitions réseau d’un même événement
  et les clics de l’auteur reconnus restent exclus dans les deux vues.
- **Par personne** classe les auteurs membres par nouveaux abonnements,
  puis renouvellements, puis comptes distincts sur les quatre sources réunies.
  Une égalité sur les trois critères donne le même rang. Les clics, les
  tentatives et les visites sans compte ne départagent personne. Les auteurs
  sans compte attiré, les invités et les auteurs inconnus restent sans rang.
- **Visiteurs uniques** déduplique les installations ou profils de navigateur
  par identifiant local aléatoire. **Comptes** déduplique les membres identifiés.
  Chaque total est calculé indépendamment des lignes par source.
- Un invité conserve la dernière visite sur le même navigateur ou la même
  installation. La première connexion non anonyme peut l’associer au compte
  pendant 30 jours. L’identifiant de visite privé ne figure jamais dans le lien.
- Le filtre 7, 30 ou 90 jours porte sur les dates de partage et de clic.
  Les ouvertures d’un lien plus ancien restent visibles sur cette période.
- Chaque paiement validé dans `payment_transactions` revient au dernier clic
  admissible de ce compte dans les 30 jours précédant le paiement. L’association
  doit déjà exister au moment du paiement. La date de fin VIP ne suffit pas à
  prouver un achat. Un premier paiement après l’initialisation de `end_sub`
  reste un premier abonnement si `member_time_before` vaut zéro et qu’aucun
  paiement antérieur valide ne figure dans l’historique.
- Les ajustements, paiements annulés, opérations gratuites et preuves en
  attente sont exclus. Les montants en GDS et USD restent séparés.

## Données et compatibilité

La fonction appelable `posterTracking` en région `northamerica-northeast1`
vérifie le code de l’expéditeur, associe chaque destination à son auteur dans
`posterLinks` (réservé au serveur) et accepte les anciens liens à UUID.
Elle enregistre les événements dans `posterShares` et `posterVisits`. Les dates
viennent du serveur et le compte de la session Firebase vérifiée. Seuls les
administrateurs peuvent lire les deux collections. Les clients ne peuvent
pas y écrire directement. Les événements d’ouverture restent des mesures de
fréquentation, sans valeur de preuve de paiement.

L’action `device` associe une installation au compte de la session Firebase
lors de sa connexion ou de sa restauration. La fonction reconnaît aussi les
installations qui partagent ou ouvrent des liens avec une session membre.
Le registre privé `posterDevices` contient uniquement une empreinte du couple
compte et installation et la date de création. Les règles existantes en
interdisent l’accès direct à tous les clients. Une ouverture depuis une
installation connue de l’auteur est exclue même après déconnexion ou
changement de compte. Une visite invitée rattachée ensuite à son propre
auteur est marquée `self`. Le tableau de bord écarte aussi les répétitions
du même appareil pour cet auteur sur la période observée.

Un navigateur réinitialisé ou un appareil jamais associé reste inconnu
jusqu’à sa première association. À l’inverse, un appareil partagé par
plusieurs personnes peut exclure des clics légitimes sur les liens de son
propriétaire. Le calcul des chiffres uniques utilise les événements existants
sans réécriture de l’historique. Aucun lien ancien ne change de destination.

Le partage et la navigation restent utilisables en cas d’échec réseau.
Une inscription du lien ou une visite qui ne parvient pas au serveur peut
manquer dans les chiffres. Les anciennes versions ignorent `ref`. La collecte
commence avec la version équipée, sans modification des profils ni des reçus.

## Validation locale

Depuis `firebase/`, exécuter séparément les deux suites.

```sh
firebase emulators:exec --only firestore,auth --project demo-choloto "node tests/firestore_rules_compatibility.mjs"
firebase emulators:exec --only firestore,auth,functions --project demo-choloto "node tests/poster_tracking.mjs"
```

Dans le dashboard, les tests `src/services/posterStats.test.ts` et
`e2e/poster.spec.ts` couvrent l’attribution et la présentation avec des
données fictives. Pour activer cette mise à jour, publier `posterTracking`
avant les clients Flutter et le dashboard. Les règles restent inchangées.
