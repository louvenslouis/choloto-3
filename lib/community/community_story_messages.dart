import 'package:flutter/material.dart';

import '/flutter_flow/internationalization.dart';

extension CommunityStoryMessages on FFLocalizations {
  String get hideAuthor => getVariableText(
      frText: 'Ne plus voir les publications de cette personne',
      enText: 'Hide posts from this person',
      crText: 'Pa montre m piblikasyon moun sa a ankò');

  String get confirmHideAuthor => getVariableText(
      frText: 'Masquer les publications de cette personne ?',
      enText: 'Hide posts from this person?',
      crText: 'Kache piblikasyon moun sa a yo?');

  String get hidePosts =>
      getVariableText(frText: 'Masquer', enText: 'Hide', crText: 'Kache');

  String get hiddenPeople => getVariableText(
      frText: 'Personnes masquées',
      enText: 'Hidden people',
      crText: 'Moun ou kache');
  String get nobodyHidden => getVariableText(
      frText: 'Aucune personne masquée',
      enText: 'No one hidden',
      crText: 'Ou pa kache pèsonn');
  String get hiddenDateUnknown => getVariableText(
      frText: 'Date inconnue', enText: 'Unknown date', crText: 'Dat enkoni');
  String get showPosts => getVariableText(
      frText: 'Réafficher', enText: 'Unhide', crText: 'Montre ankò');
  String get showAllPosts => getVariableText(
      frText: 'Tout réafficher',
      enText: 'Unhide all',
      crText: 'Montre tout ankò');
  String get confirmShowAll => getVariableText(
      frText: 'Réafficher toutes les publications masquées ?',
      enText: 'Unhide all hidden posts?',
      crText: 'Montre tout piblikasyon ou te kache yo ankò?');
  String get postsHidden => getVariableText(
      frText: 'Publications masquées',
      enText: 'Posts hidden',
      crText: 'Piblikasyon yo kache');
  String get undoHide =>
      getVariableText(frText: 'Annuler', enText: 'Undo', crText: 'Anile');

  String communityCommentAction(int count) {
    if (count == 0) {
      return getVariableText(
          frText: 'Commenter', enText: 'Comment', crText: 'Kòmante');
    }
    return getVariableText(
      frText: count == 1 ? '1 commentaire' : '$count commentaires',
      enText: count == 1 ? '1 comment' : '$count comments',
      crText: '$count kòmantè',
    );
  }

  String suspended(BuildContext context, DateTime until,
      {required bool automatic}) {
    final material = MaterialLocalizations.of(context);
    final local = until.toLocal();
    final time = material.formatTimeOfDay(TimeOfDay.fromDateTime(local),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));
    final date = languageCode == 'cr'
        ? '${local.day}/${local.month}/${local.year}'
        : material.formatShortDate(local);
    final reason = automatic
        ? getVariableText(
            frText:
                'Suspension de 24 h après 3 signalements sur le même statut.',
            enText: '24-hour suspension after 3 reports on the same post.',
            crText:
                'Ou sou sispansyon pou 24 èdtan paske 3 moun rapòte menm estati a.')
        : getVariableText(
            frText: 'La modération a suspendu votre participation.',
            enText: 'A moderator has suspended your participation.',
            crText: 'Ekip moderasyon an sispann patisipasyon w.');
    return getVariableText(
      frText: '$reason Jusqu’au $date à $time, vos statuts sont masqués. '
          'Vous ne pouvez pas publier ou modifier de statut dans Communauté ni commenter dans l’app. '
          'Les autres fonctions restent accessibles.',
      enText: '$reason Until $date at $time, your posts are hidden. '
          'You can’t post or edit in Community or comment anywhere in the app. '
          'All other features remain available.',
      crText: '$reason Jiska $date a $time, estati w yo kache. '
          'Ou pa ka pibliye ni modifye estati nan Kominote a, ni fè kòmantè nan aplikasyon an. '
          'Ou ka toujou sèvi ak tout lòt fonksyon yo.',
    );
  }

  String get editStatus => getVariableText(
      frText: 'Modifier le statut',
      enText: 'Edit status',
      crText: 'Modifye estati a');
  String get deleteStatus => getVariableText(
      frText: 'Supprimer le statut',
      enText: 'Delete status',
      crText: 'Efase estati a');
  String get saveStatus => getVariableText(
      frText: 'Enregistrer', enText: 'Save', crText: 'Anrejistre');
  String get unavailableStory => getVariableText(
        frText: 'Ce statut n’est plus disponible.',
        crText: 'Estati sa a pa disponib ankò.',
        enText: 'This status is no longer available.',
      );

  String get communityError => getVariableText(
        frText: 'Une erreur est survenue. Réessayez.',
        crText: 'Gen yon pwoblèm. Eseye ankò.',
        enText: 'Something went wrong. Please try again.',
      );

  String get communityOffline => getVariableText(
        frText: 'Connexion indisponible. Réessayez.',
        crText: 'Pa gen koneksyon. Eseye ankò.',
        enText: 'Connection unavailable. Please try again.',
      );

  String get moreComments => getVariableText(
        frText: 'Voir plus',
        crText: 'Wè plis',
        enText: 'Show more',
      );
}
