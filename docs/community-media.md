# Médias de la communauté

Le client continue à publier le texte seul dans Firestore. Les photos et les
notes vocales utilisent deux fonctions Firebase dans `northamerica-northeast1`.
Ces fonctions et le bucket Firebase Storage privé doivent être disponibles avant
la publication des clients. Aucun changement des règles de lecture du fil ou
d’accès au bucket n’est nécessaire pour les médias.

## Publication et lecture

1. Dès la sélection d’un JPEG ou PNG, le client prépare un JPEG sans EXIF
   de 1 280 pixels au plus sur le grand côté et de 240 000 octets maximum.
   L’aperçu et l’envoi utilisent le même fichier. À l’arrêt d’un vocal, le
   client compresse le WAV mono de 30 secondes maximum en gzip sans perte.
   Le média reste local jusqu’à l’envoi.
2. `communityMedia` reçoit les octets par POST, contrôle le jeton Firebase,
   la suspension, le format et la taille. Chaque tentative possède son propre
   fichier sous `communityMedia/{post}/{mediaId}.jpg` ou `.wav`. Un document
   privé `communityMediaExpiry/{mediaId}` identifie chaque tentative avant le
   transfert. Après dix minutes, un envoi inachevé peut être nettoyé.
3. Après le transfert, une transaction vérifie à nouveau les droits et le reçu
   d’archivage. Elle associe le fichier à `communityFeed/{post}/body/post`,
   crée l’entrée du fil et supprime le document de tentative. La même demande
   rejouée conserve le statut et son échéance. Les anciens clients affichent
   la légende ou le libellé de remplacement. Les réactions, commentaires,
   signalements et suppressions utilisent les chemins existants.
4. Le GET de `communityMedia` identifie le média par l’identifiant du statut.
   Il vérifie sa disponibilité avant de servir les octets aux lecteurs, invités
   compris. Le partage transmet le lien du statut. Le client ne reçoit aucun
   lien permanent vers le bucket.

### Relecture sur le même appareil

À la première ouverture d’une story, le lecteur regroupe les demandes du
même fichier. L’auteur réutilise le JPEG ou le WAV qu’il vient de publier.
La clé du cache dépend du lecteur, du serveur, du statut, de sa date de
création et de son `mediaId`. Une modification de légende ou une réaction
conserve cette clé et l’échéance initiale.

Le client garde jusqu’à douze fichiers en mémoire et écrit une copie chiffrée
en arrière-plan dans le dossier temporaire de l’application ou dans un espace
Cache Storage distinct sur le Web. La clé de chiffrement dépend du `mediaId`
fourni à la lecture du contenu autorisé. Le cache des visuels publics ne traite
aucune requête de média Communauté. Une copie absente, corrompue ou évincée
peut nécessiter un nouveau téléchargement. Si le stockage est indisponible,
le cache en mémoire continue de fonctionner.

Pour le premier affichage dans les deux secondes suivant la lecture du fil,
le client réutilise la vérification du fil. Pour relire une copie depuis
une page déjà ouverte, il demande uniquement `mediaId` et `media` au document
`body/post`. Les règles Firestore contrôlent la visibilité. Un refus, une
expiration ou une suppression invalide la copie. Si une vérification échoue
faute de connexion, le lecteur attend une nouvelle tentative. Le client
programme le nettoyage à l’échéance du statut et reprend ce nettoyage à la
prochaine lecture Communauté horodatée par Firestore après une fermeture.
Les anciens contenus sans `mediaId` conservent leur requête GET habituelle.

### Compatibilité des vocaux

Quand gzip réduit la taille, le client vérifie la prise en charge avec
`HEAD ?voice=gzip` avant l’envoi. Seule une réponse 204 active le POST
`application/gzip`. Sinon, l’envoi reste en `audio/wav`.
La fonction limite le fichier compressé et le résultat de la décompression
à 480 044 octets. La validation du format, la durée et la détection des
doublons reposent toujours sur le WAV d’origine.

Les envois compressés conservent le chemin `.wav` avec un encodage gzip dans
Storage. Le lecteur demande `voice=gzip` en plus de l’identifiant du vocal.
Si le client HTTP accepte gzip et que le fichier est compressé, il le reçoit
avec `Content-Encoding: gzip`. Les anciens lecteurs reçoivent le WAV habituel.
Une mise à jour de la seule fonction `communityMedia` suffit pour activer
ce mode. Les règles et le nettoyage des médias restent identiques.

## Expiration et suppression

- Après 24 h, le service refuse toute nouvelle lecture. À sa prochaine
  ouverture ou reprise, le dashboard archive les statistiques puis supprime
  la publication et ses sous-collections. La suppression de `body/post`
  déclenche `deleteCommunityMedia`, qui efface le fichier dans Storage.
  Un retrait par l’auteur ou la modération déclenche le même traitement.
- Après chaque nouvelle publication de photo ou de vocal, `communityMedia`
  traite jusqu’à quatre tentatives échues, en commençant par les plus anciennes.
  Pour les documents des versions précédentes, le service conserve tout fichier
  encore associé à une publication et retire uniquement l’ancienne tâche.
  Il distingue les tentatives concurrentes grâce au `mediaId`.
- Si une suppression échoue, la tentative reste disponible pour un nouvel
  envoi après une minute. Sans nouvel envoi, les fichiers abandonnés restent
  privés en attente de nettoyage. Aucun minuteur ne parcourt la collection.
  Les politiques de conservation du bucket restent indépendantes.

## Vérification locale

Depuis `firebase/`, avec les dépendances Flutter et Functions installées,
exécuter les suites sur le projet de démonstration.

```sh
firebase emulators:exec --only firestore,auth --project demo-choloto \
  "node tests/firestore_rules_compatibility.mjs"
firebase emulators:exec --only firestore,auth,storage,functions --project demo-choloto \
  "node tests/community_media.mjs && cd .. && flutter test --no-pub --dart-define=COMMUNITY_EMULATOR=true --dart-define=COMMUNITY_MEDIA_EMULATOR=true test/community_story_emulator_test.dart -r expanded"
```

La suite simule l’expiration à 24 h, la suppression du contenu par le
dashboard et un transfert interrompu. Elle vérifie la reprise de l’envoi,
la conservation du bon fichier et le nettoyage par lots dans Storage.
