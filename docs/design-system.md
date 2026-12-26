# Design system CHOLOTO

La direction **Éclat** associe le saphir, l’améthyste et l’or sur les quatre onglets de CHOLOTO. Le thème reste exclusivement sombre. La médaille violette attire le regard vers l’abonnement VIP, les deux cartes dorées donnent accès aux tirages et à la Croix de la chance, et les panneaux saphir accueillent les contenus que l’on parcourt. Pour prolonger cette direction sur un autre écran, choisir d’abord ce que l’utilisateur doit pouvoir y faire, puis le composant et la matière qui expriment ce rôle.

## Couleurs et matières

Les valeurs ci-dessous servent de repères visuels. Dans Flutter, utiliser `FlutterFlowTheme.of(context)`, puis `theme.designToken` pour accéder aux matières, espacements, rayons et ombres. [Thème et tokens](../lib/flutter_flow/flutter_flow_theme.dart)

| Rôle | Traitement visuel | Référence Flutter |
| --- | --- | --- |
| Fond de page | Noir `#000000` dans l’application. Sur l’accueil, le bleu encre `#070C19` se fond dans le noir. Des arcs saphir et quelques points de lumière éclairent la zone des stories. | `theme.primaryBackground`, `background.homeGradient` |
| Surface de lecture | Gris `#1C1C1E` pour les surfaces courantes. Les raccourcis, les résultats et les listes de Tchala reprennent le panneau saphir avec des angles éclairés, un filet fin et un rayon de 16. | `theme.secondaryBackground`, `home.panel`, `home.eclatPanel` |
| Marque et action principale | Jaune CHOLOTO `#EDB900`. Le texte et les icônes d’une action jaune sont noirs. L’onglet sélectionné reprend ce jaune sur Accueil, Tirages et Tchala. Sur VIP, il reprend le violet de l’abonnement. | `theme.primary`, `theme.onPrimary`, `home.amethystGlow` |
| Abonnement VIP | Sur l’accueil, les rayons améthyste et rose convergent vers la médaille. Les lettres VIP et le bouton reprennent le reflet de l’or. | `home.purplePrism`, `home.foil`, `vip.goldLight` |
| Tirages et Croix de la chance | Même or brossé, mêmes rayons autour de chaque objet et même titre noir. Les silhouettes du ticket et du X distinguent les deux destinations. Le token historique de ce fond doré s’appelle `membership`. | `home.membership`, `theme.onPrimary`, [texture or](../assets/images/home/brushed_gold.webp) |
| Texte sur saphir | Blanc pour les titres et bleu-gris `#B9C4D9` pour les dates, périodes et libellés secondaires. | `theme.primaryText`, `home.mutedText` |

Les titres utilisent **Google Sans Flex** à partir des styles `display`, `headline` et `title`. Les libellés et le texte courant utilisent **Inter** à partir des styles `label` et `body`. La graisse la plus forte revient aux titres des cartes et aux numéros. Sur téléphone, une date de tirage reste à 14 et un libellé de raccourci à 12. Employer le nom de la destination ou le verbe de l’action. Ajouter du texte explicatif uniquement sur demande.

Les dimensions sont exprimées en pixels logiques Flutter. L’échelle d’espacement est **4, 8, 16, 24, 32**. Les rayons sont **8, 16, 24** et `full` pour les cercles et pilules. Les cartes illustrées emploient le rayon 24. Les panneaux de lecture emploient le rayon 16. L’ombre des objets suit leur silhouette, ce qui préserve le relief sur une surface peu éclairée.

## En-têtes de page

Le dégradé vertical couvre toute la largeur de l’en-tête et s’efface au bas de celui-ci. Le saphir identifie les pages générales, l’améthyste les pages VIP et d’abonnement. Les titres, les illustrations et les commandes s’alignent sur les marges du contenu. Sur ordinateur, l’accueil intègre la marque et la navigation à son en-tête. [Fond partagé](../lib/flutter_flow/flutter_flow_theme.dart) · [Barre de titre](../lib/components/page_header_app_bar.dart)

Sur Tirages et Tchala, le motif saphir souligne l’illustration à droite. Sur VIP, les arcs améthyste rejoignent la médaille. Garder la partie sombre du dégradé derrière les titres. Les reflets, les rayons et la trame sont dessinés par [EclatPainter](../lib/components/eclat_painter.dart) à partir des couleurs du thème.

## Composition de l’accueil

| | Téléphone | Grand écran |
| --- | --- | --- |
| En-tête | Logo et nom à gauche, statistiques, réglages et assistance à droite. Navigation en bas. | Marque à gauche, navigation au centre, statistiques et réglages à droite. |
| Stories et cartes | Bulles, **20** d’espace, carte VIP pleine largeur, puis **28** d’espace pour laisser dépasser les rubans et les objets des cartes dorées. Les deux cartes sont séparées de **12**. | Les bulles précèdent la grille de **32**. VIP à gauche, cartes dorées empilées à droite. Le bas de la Croix s’aligne sur le bas de la carte VIP. |
| Résultats et raccourcis | Les derniers résultats suivent les cartes dorées après **16** d’espace. Les quatre raccourcis suivent les résultats après **16**. | Résultats sous la carte VIP et raccourcis en grille de deux sur deux sous les cartes dorées. |

La grille passe à deux colonnes dès que le contenu dispose de **656** de largeur au réglage de texte normal, soit 392 pour le VIP, 16 de gouttière et 248 pour les cartes dorées. À partir de **960** de largeur de contenu, la gouttière passe à **24**. Le contenu est centré et plafonné à **1 248**. Avec un texte agrandi, les cartes s’empilent et les raccourcis peuvent revenir sur deux lignes. La navigation conserve quatre destinations, **Accueil, Tirages, VIP et Tchala**. [Grille de l’accueil](../lib/components/home_feature_section.dart) · [Cadre de page](../lib/components/home_page_scaffold.dart) · [Navigation](../lib/main.dart)

## Composants et comportements

**Bulles de story.** Bingo, YouTube et Communauté occupent chacun un cercle de 72. YouTube et Communauté reprennent le lettrage incliné ivoire-or du billet BINGO, souligné d’un filet doré. Le bas des miniatures vidéo se fond dans le saphir pour garder le nom lisible. Les cinq boules suffisent à identifier Bingo. Une story à découvrir a un anneau doré de 4, une story vue un anneau acier de 2. Le compteur apparaît à partir de deux contenus. Le chargement et l’action de réessai occupent chacun un emplacement de même taille. Le bouton « + » précède Bingo. Il ouvre la rédaction pour un membre connecté et la connexion pour un invité. Tout le monde peut lire, aimer, signaler et partager un statut. Les membres peuvent aussi commenter et gérer leurs propres statuts depuis le menu du lecteur. Une modification conserve l’échéance initiale. Le fil présente les statuts et les commentaires sans afficher l’UID de l’auteur. La pastille « Communauté » suit YouTube et regroupe les statuts des dernières 24 heures. À l’échéance, le lecteur et l’éditeur retirent le statut. À l’ouverture du dashboard administrateur, celui-ci efface directement dans Firestore les publications expirées et leurs sous-collections par lots. Seules leurs statistiques anonymes sont conservées. Ces deux entrées restent accessibles même quand Bingo et YouTube sont vides. Cette direction artistique porte sur les bulles d’entrée. Le contenu et les interactions de chaque lecteur suivent leur propre interface. [Bulle](../lib/components/home_story_bubble.dart) · [Rangée](../lib/components/home_stories_rail.dart)

**Médias de la communauté.** Le bouton « + » ouvre le même éditeur pour un texte, une photo ou une note vocale de 30 secondes au maximum. Le micro et la galerie sont à côté de « Publier ». On peut vérifier le média, le retirer et ajouter une légende facultative. Le lecteur conserve les proportions de la photo et attend un appui avant de charger un vocal. Modifier la légende garde la date de publication. Le serveur coupe la lecture à 24 h et le nettoyage des [fichiers de la communauté](community-media.md) fonctionne même si le dashboard reste fermé.

**Carte Abonnement VIP.** Le titre et le bouton occupent la gauche. La médaille peut dépasser légèrement du cadre à droite. Toute la carte ouvre l’espace VIP. Lorsque l’abonnement a expiré, un bandeau compact placé avant les stories donne accès au renouvellement. Sa surface saphir est entièrement activable. La médaille améthyste identifie le VIP et le lien doré invite au renouvellement. Avant l’échéance, le rappel en fenêtre reprend la matière améthyste du pass et le bouton jaune. Les cartes de suivi de l’abonnement et du paiement reprennent le panneau saphir des résultats. [Carte VIP](../lib/components/home_feature_section.dart) · [Bandeau de renouvellement](../lib/components/rappel_fin_abonnement_widget.dart)

**Cartes Derniers tirages et Croix de la chance.** Utiliser le même composant, les mêmes marges et la même matière pour les deux entrées. Le ticket est incliné. Le X remplit davantage son cadre carré, il est donc affiché à **92 %** de l’échelle du ticket pour donner aux deux illustrations un poids visuel comparable. Sur un petit écran, les titres peuvent passer sur deux lignes. [Carte et relief des illustrations](../lib/components/home_feature_card.dart)

**Raccourcis 3D.** Chaque destination associe un objet détouré et un libellé court. Les objets partagent une ligne de base dans un seul panneau saphir. Conserver leur ordre et leurs proportions. Saints mène directement au calendrier des saints de Tchala. [Composant des raccourcis](../lib/components/home_shortcuts.dart) · [Destinations](../lib/autres/home/home_widget.dart)

| YouTube | Saints | Tchala | Historique VIP |
| :---: | :---: | :---: | :---: |
| <img src="../assets/images/home/shortcut_video.webp" width="64" alt="Bouton de lecture rouge en relief"> | <img src="../assets/images/home/shortcut_saints.webp" width="64" alt="Calendrier ivoire et or"> | <img src="../assets/images/home/shortcut_tchala.webp" width="64" alt="Livre vert à fermoir doré"> | <img src="../assets/images/home/shortcut_history.webp" width="64" alt="Montre à gousset violette et or"> |

**Derniers résultats.** New York et Floride partagent un panneau avec un séparateur fin. Chaque ligne présente le logo du marché, son nom, la période, la date et les numéros sur des boules jaunes lisses au reflet discret. Les chiffres épousent légèrement la courbure de la boule. Le numéro reste un seul texte accessible, zéros initiaux compris. L’en-tête réunit le titre, l’actualisation et l’accès à tous les tirages. Les lignes utilisent les mêmes marges à gauche et à droite. Si la largeur manque, les boules passent sous le nom du marché. Le chargement, l’absence de résultat et l’indisponibilité s’affichent dans la ligne concernée. [Panneau des résultats](../lib/components/tirages_home_widget.dart)

**Assistance.** Le bouton circulaire reste dans l’en-tête sur téléphone pour laisser les boules et les raccourcis accessibles. Sur grand écran, il flotte en bas à droite. Sa cible mesure 48. Une pastille rouge apparaît pour les messages d’assistance en attente, avec un affichage plafonné à `99+`. Le lecteur d’écran reçoit le nombre réel. [Bouton et pastille](../lib/components/home_header_actions.dart) · [Disposition des résultats](../lib/components/tirages_home_widget.dart)

## Paramètres

Les préférences, le compte et l’aide utilisent les panneaux saphir et l’en-tête partagé. Les sections s’empilent sur téléphone. Sur grand écran, les préférences occupent la colonne de gauche. Chaque réglage affiche sa valeur actuelle et une coche identifie le choix actif dans le sélecteur.

Les préférences sont propres à l’appareil. Le marché choisi apparaît en premier dans les derniers résultats de l’accueil. New York et la Floride restent tous deux visibles. Les tailles de lecture « Grand » et « Très grand » appliquent un minimum de 120 % et 140 % tout en respectant un agrandissement système supérieur. Les animations peuvent également suivre l’appareil ou être réduites dans l’application. [Paramètres](../lib/settings/parametres/parametres_widget.dart) · [Préférences locales](../lib/settings/device_preferences.dart)

Dans Compte, le téléphone et la date de naissance sont modifiables depuis les paramètres et le profil. Les membres peuvent choisir les cinq types de notifications Web pour leurs navigateurs inscrits. Le commutateur du navigateur contrôle la réception sur cet appareil. Un visiteur sans compte peut s’inscrire aux alertes BINGO.

**Afficher mon nom d’utilisateur** est désactivé par défaut dans Paramètres → Compte. Le choix suit le compte sur tous les appareils. Il s’applique aux publications et commentaires de Communauté ainsi qu’aux commentaires BINGO et à leurs aperçus, y compris les anciens contenus encore disponibles. Le commutateur indique le nom du profil qui sera affiché. Sans nom, il ouvre l’éditeur et laisse la publication du nom désactivée.

L’application consulte uniquement le nom rendu public par le membre. Une désactivation retire le nom des contenus déjà affichés. Une lecture hors connexion, absente ou refusée conserve la présentation anonyme. Les coordonnées, la photo et l’identifiant restent hors du fil. La modération conserve son accès aux comptes. [Visibilité du nom](../lib/services/public_username.dart)

## Page Tirages

L’en-tête saphir réunit le titre et le bouton d’actualisation à gauche, le ticket à droite. Chaque date ouvre un panneau de lecture. À gauche du résultat figurent le logo du marché, son nom et la période. À droite, les numéros à deux ou trois chiffres reprennent les mêmes boules jaunes que sur l’accueil. Sur l’accueil et dans l’historique, toute la surface du logo ouvre l’aperçu de partage du tirage choisi. Une pastille jaune avec un pictogramme noir se superpose au coin inférieur droit du logo. Le JPEG réunit le marché, la période et la date disponibles, les boules dans leur ordre de publication et la signature CHOLOTO. Les logos à lettrage foncé disposent d’un fond clair pour rester lisibles sur le saphir.

L’historique se lit de haut en bas sur téléphone. Sur grand écran, les résultats d’une journée occupent deux colonnes et se lisent de gauche à droite. Un texte agrandi peut ramener la grille à une colonne et faire passer les boules sous le nom du marché. L’onglet Tirages reprend la navigation basse ou l’en-tête horizontal de l’accueil selon la largeur. [Page Tirages](../lib/tirages/tirages/tirages_widget.dart) · [Ligne de résultat](../lib/tirages/tirages/tirage_result_row.dart) · [Boule de résultat](../lib/components/draw_result_chip.dart)

## Page VIP

La [soie améthyste](../assets/images/vip_predictions/amethyst_silk.webp) se fond dans le fond bleu nuit de la page et suit la courbe de la médaille. Sur téléphone, le portrait cerclé d’or, le nom du membre et la médaille d’ancienneté partagent la largeur de l’en-tête. Sur grand écran, le portrait s’agrandit dans la colonne de gauche. La médaille se pose sur son bord inférieur droit, dans une rosace dorée. Le nom du badge apparaît en or clair sous le nom du membre dès que le rang est connu. Les initiales remplacent une photo absente ou indisponible. Toucher le portrait ouvre le profil, toucher la médaille affiche le rang et les jours VIP cumulés. [En-tête VIP](../lib/components/vip_page_header.dart) · [Médaille du membre](../lib/accomplissements/member_vip_badge.dart)

Deux boutons flottent au bas de la page VIP, au-dessus de la navigation mobile. À gauche, une montre à gousset accompagne « Historique ». À droite, une tasse et des pièces accompagnent « Pourboire ». Leur liseré champagne délimite une zone tactile de 48 de haut. La zone de défilement s’arrête au-dessus des deux boutons sur téléphone et sur grand écran, avec ou sans BINGO. Si le texte agrandi manque de place, chaque illustration conserve son libellé accessible. [Boutons flottants VIP](../lib/components/vip_floating_actions.dart)

Sous la date, une lune accompagne le soir et un soleil accompagne le tirage de midi. Le cadran doré reprend exactement le pourcentage publié. Il disparaît en l’absence de valeur. Avec du texte agrandi, le libellé et la valeur occupent leur propre ligne.

Le [lecteur audio VIP](../lib/components/vip_audio_bar.dart) apparaît sous le tirage et avant les cartes uniquement si la publication propose un vocal. Le bouton doré lance l’écoute. La forme d’onde améthyste se remplit en or et permet de se déplacer. Le retour de dix secondes reste accessible pendant la lecture. En défilant, le lecteur se fixe en haut de la zone de lecture. Les repères facultatifs du dashboard activent le filet doré de la rubrique annoncée, y compris dans l’historique. Changer d’onglet ou quitter la page suspend la lecture.

La typographie de la page et de l’historique partage les rôles de `vip.typography`. Google Sans Flex donne aux noms de membre et aux titres de page leur largeur naturelle. Pour les prédictions, la même police utilise des chiffres tabulaires et un dessin plus étroit. Une valeur courte et isolée peut ainsi être plus grande, et chaque chiffre d’une série garde la même avance, y compris le zéro initial. Les signes de liaison de Mariage et Extra sont dorés et plus légers que les chiffres. Les noms des sept rubriques utilisent le style `predictionTitle` en lettres droites, légèrement espacées, couleur or clair. Un losange centré entre deux filets surmonte le nom. Les marchés et les commandes utilisent Inter semi-gras. [Rôles typographiques](../lib/flutter_flow/flutter_flow_theme.dart)

La grille des prédictions réserve **12** entre les cartes en format compact et **16** sur grand écran. Le nom de la rubrique apparaît directement sur le fond velouté, en bas à gauche, aligné avec le bloc de chiffres. À droite, la couronne désigne Favori, une main soutenant une sphère turquoise représente Soutni, le boulier évoque Boloto et les alliances identifient Mariage. Trois gemmes et un trèfle à quatre feuilles distinguent les deux longueurs de numéros. Un coffre étoilé illustre Extra. La carte mesure les valeurs et le titre avant de placer l’objet à leur droite ou sous les valeurs, en conservant le rapport 4:3 de l’image. Sur le fond bleu nuit, des lignes fines convergent vers le reflet coloré de l’objet. Un filet doré souligne deux angles opposés du cadre arrondi. Les rangées apparaissent une seule fois, en décalé. Avec la réduction des animations, elles apparaissent immédiatement.

Favori et Soutni occupent la première rangée. Chaque carte aligne les marchés à gauche et leurs numéros à droite. Un filet sépare les marchés. Une valeur trop longue passe sous son marché. Boloto réunit les trois numéros sur une ligne dès que la largeur le permet. Dans Mariage et Extra, les deux nombres et leur signe de liaison s’alignent en trois colonnes. Les zéros initiaux, les signes publiés et l’ordre de lecture sont conservés. Les cartes 3 chiffres et 4 chiffres superposent leurs deux sélections. Les autres séries se lisent de gauche à droite dans des colonnes régulières. Les sélections longues disposent d’une ligne entière. Sur téléphone, Extra prend toute la dernière rangée. Son titre, sa combinaison et le coffre s’alignent côte à côte quand leur largeur le permet. Sur grand écran, 3 chiffres, 4 chiffres et Extra partagent une rangée. En très faible largeur ou avec du texte agrandi, les rubriques passent sur une colonne. [Cartes de prédiction](../lib/components/vip_prediction_panel.dart)

L’offre mensuelle prend la forme d’un billet améthyste avec des encoches et un cachet doré autour de la durée. Il regroupe les tarifs, le bouton « Devenir VIP » et l’assistance. Une carte saphir distincte compare les accès gratuits et VIP. [Offre mensuelle](../lib/settings/devenir_v_i_p/devenir_v_i_p_widget.dart)

La carte [BINGO du VIP](../lib/autres/bingo/bingo_card_v_i_p/bingo_card_v_i_p_widget.dart) s’affiche repliée. Un seul filet améthyste de 1,5 entoure la carte avec un rayon de 24. Les coins intérieurs restent concentriques pendant l’ouverture. Le bandeau se fond dans le panneau et les résultats empilés laissent au moins 8 d’espace avant les réactions. Les cinq boules rebondissent une fois de B à O sur le bandeau améthyste. Le chevron indique le sens de l’ouverture et le bandeau entier reste activable. Le lecteur d’écran annonce le nom, l’état et l’action dans la langue choisie.

À l’ouverture, un reflet traverse le premier jeton doré de 58 sur fond saphir. La réduction des animations conserve la carte au repos. Le calendrier garde ses jetons de 48 sur fond améthyste et le lecteur de stories conserve ses propres cartes.

## Stories Communauté

Les deux bulles en relief identifient le fil sur l’accueil et dans l’avatar cerclé d’or. L’en-tête affiche « Communauté » ou le nom rendu public par l’auteur. Le texte seul est centré directement sur le noir du lecteur, sans cadre ni décor. La photo reste entière et nette devant une copie floutée de la même image qui remplit le lecteur. Pour un vocal, le flou reprend la forme de l’onde sonore dès que la personne lance la lecture. Les légendes apparaissent sous le média. Les textes longs défilent au-dessus des commandes.

Le partage doré transmet le lien du statut. Sous ce bouton, une barre saphir affiche « Commenter », « 1 commentaire » ou le nombre de commentaires au pluriel. Elle ouvre la discussion publique avec le champ de réponse en bas pour les membres connectés. Le clavier s’ouvre directement si la discussion est vide. À droite, le bouton rond en forme de cœur affiche les mentions J’aime dans une pastille et se remplit quand on aime le statut. [Commandes du lecteur](../lib/community/community_story_viewer.dart) · [Contenus](../lib/community/community_story_content.dart)

Le menu à trois points permet de signaler une publication, de gérer ses propres statuts ou de masquer ceux d’une autre personne sans afficher son identité. Une fois le choix confirmé, ses publications disparaissent du fil et des liens ouverts par ce lecteur. Le choix s’applique aux prochains statuts et suit le compte. Pour un visiteur, il reste sur l’appareil.

« Annuler » permet de revenir sur un masquage immédiatement. La liste « Personnes masquées » reste accessible dans les préférences et dans le menu du lecteur, même quand le fil est vide. Seules la date et l’heure du masquage servent de repère. « Réafficher » rétablit les publications d’une personne. « Tout réafficher » demande confirmation et s’applique aux entrées de la liste affichée.

Un appui à gauche ou à droite change de statut. Maintenir le doigt suspend la lecture. Le balayage horizontal change de statut. Quand le contenu tient à l’écran, un balayage vers le haut ouvre les commentaires et un balayage vers le bas ferme le lecteur. Un texte ou une photo reste visible au moins sept secondes avant le passage automatique. Cette durée augmente avec la longueur du message et le décompte attend l’affichage de la photo. Un vocal démarre sur demande et la progression suit la lecture. La réduction des animations et la navigation accessible désactivent le passage automatique. [Lecteur](../lib/community/community_story_viewer.dart)

## Stories BINGO

Le décor **Éclat** remplit le lecteur du bord gauche au bord droit. Sur le Web, il reste dans le cadre portrait. Le saphir et l’améthyste se rejoignent dans le halo derrière le billet. Les boules B et O débordent volontairement sur les côtés. La date utilise le bleu-gris de l’accueil et l’avatar reprend les cinq boules de la bulle. La bulle d’accueil et les jours du calendrier conservent leur fond améthyste.

Les rayons tournent lentement derrière les boules. Deux halos bleu et rose se croisent, les étoiles scintillent en décalé et un reflet suit l’arc supérieur. La lumière suit la progression du statut et s’arrête pendant un appui long, la consultation des commentaires ou le partage. Dans le lecteur mixte, seule la page BINGO visible anime le décor. La réduction des animations et l’export JPEG conservent le fond fixe. [Lumières de la story](../lib/autres/bingo/bingo/bingo_eclat_painter.dart)

Chaque résultat occupe un statut avec un segment de progression. Le billet noir à tranche dorée porte le numéro en Google Sans Flex avec des chiffres tabulaires, une face ivoire-or et une ombre en relief. Les reflets restent sur la tranche. Numéro, lot et marché tiennent côte à côte si leur largeur le permet. Sinon, les détails passent sous le numéro. Les zéros et les caractères de liaison sont conservés. [Billet adaptatif](../lib/autres/bingo/stackbingo/bingo_story_result_ticket.dart)

Les cinq boules rebondissent de B à O pendant 1,2 seconde, puis marquent une pause de 0,8 seconde. À l’ouverture de chaque résultat, les confettis passent au premier plan sur toute la page, de l’en-tête aux boutons. Sur le Web, ils dépassent du cadre portrait. Ils laissent passer les gestes et restent absents des autres stories. Le billet monte de 10 pixels logiques et se pose en 460 ms. Une impulsion haptique accompagne le départ. Si les effets sonores sont activés, la [fanfare](../assets/audios/bingo_fanfare.mp3) démarre une seule fois avec les confettis. Avec la réduction des animations, le billet et les boules restent immobiles et la célébration est désactivée.

Le partage doré occupe toute la largeur du groupe, à 8 pixels au-dessus des réactions. Le bouton améthyste « J’ai gagné » associe le trophée à une pastille dorée qui compte les gains déclarés pour la publication. Le bouton saphir « Pas joué » porte un visage en aplats avec deux larmes bleues, sans compteur. La carte VIP conserve le total des deux réactions. Une réaction sélectionnée devient dorée avec une coche. Les trois boutons utilisent le rayon 16 et une cible tactile d’au moins 48. Le champ de commentaire suit les réactions. Une réaction enregistrée ouvre une fenêtre améthyste avec le billet et son bouton de partage. En cas de gain, la fenêtre propose aussi le bouton Pourboire du VIP.

Au-dessus du partage, une bulle affiche le seul commentaire public disponible. À partir de deux messages, les trois plus récents au maximum forment une pile. Le plus récent passe devant à l’ouverture, avec deux lignes et le compteur. Les autres restent lisibles sur une ligne. Sur un écran court avec le texte agrandi, deux bulles restent visibles et les trois messages passent à tour de rôle au premier plan. Les messages changent de place toutes les trois secondes sans déplacer les boutons. Un appui sur la pile ouvre la discussion. Les pauses du lecteur figent la pile et la réduction des animations conserve le premier ordre. [Pile de commentaires](../lib/autres/bingo/bingo/bingo_story_comments.dart)

Le **JPEG** de 1 080 pixels de large reprend le carré central du décor avec les boules au repos et le billet affiché. L’en-tête du lecteur, les boutons, les commentaires et les confettis animés restent hors de l’image. Seul le partage depuis la fenêtre de gain ajoute le bandeau doré localisé au-dessus du carré. La signature « DÒMI PÒV, LEVE RICH! », « Inskri nan VIP CHOLOTO a » et « app.choloto.com » figure sous le carré. La lecture reprend à la fermeture du partage. [Affiche BINGO](../lib/autres/bingo/bingo/bingo_shareable_story.dart)

## Accomplissements et assistance

Dans Accomplissements, la série de jours, les statistiques et les badges utilisent le panneau saphir des résultats. Le compteur de jours et la progression reprennent l’or CHOLOTO. L’illustration du trophée et les illustrations de badges gardent leur place. Après les badges de 3, 7, 14 et 30 jours, chaque nouveau seuil triple (90, 270, 810…). La collection expose les paliers gagnés et le prochain à atteindre. Le record conserve les badges après une interruption, tandis que la série en cours détermine les jours restants.

L’assistant guidé et la carte de contact du suivi d’abonnement reprennent le panneau saphir. La sélection d’une réponse utilise la même ligne à coche que les préférences. L’action de contact du suivi d’abonnement est dorée.

## Page Croix de la chance

La Croix et son historique partagent le même [en-tête saphir](../lib/croix/croix_page_layout.dart). La flèche de retour et le titre restent visibles pendant le défilement. Sous l’affiche, « Historique Croix de la chance » suit « Partager le visuel ». Les boutons occupent chacun une ligne sur téléphone et se placent côte à côte quand la largeur et la taille du texte le permettent. La consultation de l’historique reste réservée aux membres VIP.

Le fond de l’affiche reprend le jaune CHOLOTO et le grain du métal brossé. Le titre et la date complète sont imprimés en noir, dans l’axe du X doré de l’accueil. Les huit nombres blancs se lisent sur des médaillons anthracite. Toucher le X lance une onde qui secoue brièvement chaque médaillon à son passage. Les cases vides gardent leur place. L’affiche reste immobile lorsque la réduction des animations est activée et dans le JPEG partagé. Le bouton jaune « Partager le visuel » exporte l’affiche en JPEG. Une bande sombre au bas de l’image partagée porte la signature « app.choloto.com ». [Affiche de la Croix](../lib/components/cross_widget.dart) · [Matière de la carte](../lib/components/cross_poster_surface.dart)

## Stories YouTube

Dans le lecteur de l’accueil et le lecteur mixte, la miniature remplit le fond en flou. Au premier plan, elle reste nette au format 16:9, avec des coins arrondis et sans bordure. Le titre figure directement sur le fond, sous la vidéo ou à côté en paysage sur un écran court. Les titres longs défilent au-dessus du bouton doré « Regarder sur YouTube », seule action qui ouvre la vidéo.

Les appuis latéraux et les balayages horizontaux changent de vidéo. Le décompte de 15 secondes se suspend au toucher et pendant l’ouverture de la vidéo. Un balayage vers le bas ferme le lecteur quand le contenu tient à l’écran. En navigation accessible ou avec les animations réduites, le passage à la vidéo suivante reste manuel. [Lecteur](../lib/youtube/youtube_story.dart) · [Miniature et titre](../lib/youtube/youtube_story_content.dart)

## Page YouTube

L’en-tête saphir réunit la flèche de retour et le titre YouTube. Sur téléphone, la première vidéo dispose d’une grande vignette et les suivantes se lisent en lignes compactes. La grille passe à deux puis trois colonnes selon la largeur disponible et la taille du texte. Les vignettes gardent un format 16:9. [Page YouTube](../lib/youtube/youtube_widget.dart)

## Page Tchala

Le livre vert du raccourci de l’accueil identifie les symboles. Le calendrier ivoire et or identifie les saints. Les deux illustrations occupent la droite du même en-tête dégradé que sur Tirages. La sélection des onglets reprend le jaune de la navigation. Les numéros associés à chaque symbole reprennent les boules jaunes lisses des Tirages, avec leurs chiffres légèrement courbés. Les boules reviennent à la ligne quand l’espace manque. Toucher un numéro déclenche un rebond élastique avec compression et étirement, désactivé en mode de réduction des animations. [Bandeau partagé](../lib/components/illustrated_page_header.dart) · [Page Tchala](../lib/tchala/tchala_widget.dart)

Le calendrier donne la priorité à la célébration du jour, ou à la prochaine date répertoriée. L’agenda regroupe les saints fêtés le même jour et permet de changer de mois. Sur téléphone, choisir un autre mois donne directement accès à sa liste. Sur grand écran, les prochaines fêtes et l’agenda mensuel se lisent côte à côte. Une recherche par nom ou par date porte sur toute l’année. [Calendrier des saints](../lib/tchala/saints_calendar.dart) · [Choix des dates et sources](saints-calendar.md)

## Mouvement et accessibilité

- **À l’entrée**, un reflet traverse une fois l’améthyste pendant que la médaille se pose. Les objets des quatre raccourcis se posent en décalé, à 55 ms d’intervalle. Le ticket, le livre et le calendrier utilisent la même [animation d’entrée](../lib/components/eclat_entrance.dart). Un mouvement du pointeur incline légèrement la carte VIP. Sur une story à découvrir, seul le reflet de l’anneau se déplace.
- **À l’appui**, l’objet d’un raccourci se comprime brièvement. Le libellé et la zone tactile restent en place. Dans la barre mobile, la pastille de sélection rebondit brièvement. Pour une commande à icône, reprendre le focus visible, l’infobulle localisée et la cible de 48 des commandes d’en-tête.
- **À l’arrivée d’un nouveau tirage**, les boules du marché concerné basculent puis se posent. Sur l’accueil et dans l’historique, toucher une boule déclenche le même rebond élastique que dans Tchala. Le premier affichage est stable. Respecter le réglage système de réduction des animations et conserver la lisibilité de chaque état à l’arrêt.

## Effets sonores

La navigation, l’actualisation, les cartes, les raccourcis et les boules restent silencieux, même quand les effets sonores sont activés.

Le réglage **Paramètres → Préférences → Effets sonores** est désactivé par défaut et mémorisé sur l’appareil. Il commande uniquement la fanfare des stories BINGO. Les animations, le retour tactile, les notifications et les messages vocaux conservent leurs propres comportements. [Fanfare des stories](../lib/autres/bingo/bingo/bingo_screen_confetti.dart) · [Tests des sons et du mouvement](../test/interface_sounds_test.dart)

## Réutilisation et vérification

Pour ajouter un accès rapide à une fonctionnalité, partir d’un raccourci existant. Pour ajouter un contenu à consulter, partir du panneau de résultats. Pour une action dans un formulaire ou un dialogue, reprendre les composants et les surfaces de ce parcours. Les textures et les grandes illustrations ont leur place sur les cartes de mise en avant. [Composants Flutter](../lib/components/) · [Illustrations de l’accueil](../assets/images/home/)

Avant de valider une évolution, vérifier l’accueil à 320 et 390 de large, le passage en deux colonnes sur tablette et le rendu Web à 1 440. Essayer le texte agrandi, les trois langues (français, anglais, créole haïtien), la réduction des animations et les deux apparences du système. Le rendu de l’app reste sombre. Vérifier le contraste du texte sur la matière réelle, le focus et l’accès à la dernière commande près du bouton d’assistance.

Exécuter `flutter test test/theme_test.dart test/home_presentation_test.dart`, les tests du composant modifié, puis `flutter analyze`. Lorsqu’un choix visuel partagé évolue, mettre à jour ensemble le thème ou le composant, son test et cette référence. [Tests du thème et des contrastes](../test/theme_test.dart) · [Tests de présentation de l’accueil](../test/home_presentation_test.dart) · [Consignes du dépôt](../AGENTS.md)
