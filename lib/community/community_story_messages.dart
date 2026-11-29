import 'package:flutter/material.dart';

import '/flutter_flow/internationalization.dart';

extension CommunityStoryMessages on FFLocalizations {
  String suspended(BuildContext context, DateTime until) {
    final material = MaterialLocalizations.of(context);
    final local = until.toLocal();
    final time = material.formatTimeOfDay(TimeOfDay.fromDateTime(local),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));
    final date = '${material.formatMediumDate(local)} $time';
    return getVariableText(
      frText: 'Écriture suspendue jusqu’au $date.',
      enText: 'Posting and commenting suspended until $date.',
      crText: 'Ou pa ka pibliye ni fè kòmantè jiska $date.',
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
