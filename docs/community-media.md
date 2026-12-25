# Médias de la communauté

Le client continue à publier le texte seul dans Firestore. Les photos et les
notes vocales utilisent trois fonctions Firebase dans `northamerica-northeast1`.
Ces fonctions et le bucket Firebase Storage privé doivent être disponibles avant
la publication des clients. Aucun changement des règles de lecture du fil ou
d’accès au bucket n’est nécessaire pour les médias.

## Publication et lecture

1. Le client prépare un JPEG sans EXIF à partir d’un JPEG ou PNG, ou enregistre
   un WAV mono de 30 secondes au maximum. Le média reste local jusqu’à l’envoi.
2. `communityMedia` reçoit les octets par POST, contrôle le jeton Firebase,
   la suspension, le format et la taille. Chaque tentative possède son propre
   fichier sous `communityMedia/{post}/{mediaId}.jpg` ou `.wav`. Un document
   privé `communityMediaExpiry/{mediaId}` précède l’envoi et permet de supprimer
   un fichier abandonné au bout de dix minutes.
3. Après le transfert, une transaction vérifie à nouveau les droits et le reçu
   d’archivage. Elle associe le fichier à `communityFeed/{post}/body/post`,
   crée l’entrée du fil et fixe l’échéance du nettoyage à 24 h. La même demande
   rejouée conserve le statut et son échéance. Les anciens clients affichent
   la légende ou le libellé de remplacement. Les réactions, commentaires,
   signalements et suppressions utilisent les chemins existants.
4. Le GET de `communityMedia` reçoit uniquement l’identifiant du statut.
   Il vérifie sa disponibilité avant de servir les octets aux lecteurs, invités
   compris. Le partage transmet le lien du statut. Le client ne reçoit aucun
   lien permanent vers le bucket.

## Expiration et suppression

- Dès 24 h, les nouvelles lectures sont refusées. Cloud Scheduler lance
  `expireCommunityMedia` chaque minute. La fonction supprime les fichiers
  échus puis leur contenu Firestore et le document de nettoyage. Un échec
  conserve la tâche pour le prochain passage.
- Une suppression par l’auteur ou la modération déclenche
  `deleteCommunityMedia` à la suppression du document de contenu. Le nettoyage
  reste possible si le dashboard a déjà archivé ou supprimé le reste du statut.
- Le dashboard conserve son traitement des autres sous-collections et des
  statistiques anonymes. Les politiques de conservation et de restauration
  du bucket sont indépendantes de la suppression de l’objet actif.

## Vérification locale

Depuis `firebase/`, avec les dépendances Flutter et Functions installées,
exécuter les suites sur le projet de démonstration.

```sh
firebase emulators:exec --only firestore,auth --project demo-choloto \
  "node tests/firestore_rules_compatibility.mjs"
firebase emulators:exec --only firestore,auth,storage,functions --project demo-choloto \
  "node tests/community_media.mjs && cd .. && flutter test --no-pub --dart-define=COMMUNITY_EMULATOR=true --dart-define=COMMUNITY_MEDIA_EMULATOR=true test/community_story_emulator_test.dart -r expanded"
```

La suite simule l’échéance et appelle directement le gestionnaire planifié.
Elle vérifie la disparition du fichier dans Storage, y compris après un
échec, sans attendre une journée ni utiliser la production.
