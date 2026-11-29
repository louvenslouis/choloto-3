import 'package:flutter/widgets.dart';

import '/flutter_flow/internationalization.dart';

String supportText(BuildContext context, String key) {
  final values = _supportLabels[key]!;
  return FFLocalizations.of(context).getVariableText(
    frText: values[0],
    enText: values[1],
    crText: values[2],
  );
}

const _supportLabels = <String, List<String>>{
  'downloadReceipt': [
    'Télécharger le reçu PDF',
    'Download PDF receipt',
    'Telechaje resi PDF la'
  ],
  'receiptError': [
    'Téléchargement impossible. Réessayez.',
    'Unable to download the receipt. Try again.',
    'Telechajman resi a pa mache. Eseye ankò.'
  ],
  'botPaymentUnavailable': [
    'Ce moyen de paiement est indisponible. Contactez l’équipe pour obtenir les informations à jour.',
    'This payment method is unavailable. Contact the team for current details.',
    'Mwayen peman sa a pa disponib. Pale ak ekip la pou jwenn enfòmasyon ki ajou yo.'
  ],
  'botPaymentPrice': ['Prix', 'Price', 'Pri'],
  'botPaymentDuration': ['Durée', 'Duration', 'Dire'],
  'botPaymentMonths': ['mois', 'month(s)', 'mwa'],
  'botPaymentAccount': ['Compte', 'Account', 'Kont'],
  'botPaymentRecipient': ['Bénéficiaire', 'Recipient', 'Benefisyè'],
  'botImageWaiting': [
    'Image envoyée. Veuillez attendre qu’un membre de l’équipe vérifie votre demande. Seul un membre de l’équipe peut la valider.',
    'Image sent. Please wait for a team member to review your request. Only a team member can validate it.',
    'Imaj la voye. Tanpri tann yon moun nan ekip la verifye demann ou an. Se sèlman yon moun nan ekip la ki ka valide li.'
  ],
  'botLoginRequired': [
    'Connectez-vous ou créez un compte pour poursuivre cette étape.',
    'Sign in or create an account to continue this step.',
    'Konekte oswa kreye yon kont pou kontinye etap sa a.'
  ],
  'botSignIn': ['Se connecter', 'Sign in', 'Konekte'],
  'botSendPaymentProof': [
    'Envoyer la preuve de paiement',
    'Send payment proof',
    'Voye prèv peman an'
  ],
  'botSendImage': ['Envoyer une image', 'Send an image', 'Voye yon imaj'],
  'botTitle': ['Assistant CHOLOTO', 'CHOLOTO assistant', 'Asistan CHOLOTO'],
  'botContinue': ['Continuer', 'Continue', 'Kontinye'],
  'botBack': ['Retour', 'Back', 'Retounen'],
  'botRestart': ['Recommencer', 'Start over', 'Rekòmanse'],
  'botContact': ['Parler à l’équipe', 'Contact the team', 'Pale ak ekip la'],
  'botContacted': [
    'Demande envoyée à l’équipe.',
    'Request sent to the team.',
    'Demann nan voye bay ekip la.'
  ],
  'botUnavailable': [
    'Assistant indisponible. Vous pouvez écrire à l’équipe.',
    'Assistant unavailable. You can message the team.',
    'Asistan an pa disponib. Ou ka ekri ekip la.'
  ],
  'botSendError': [
    'Envoi impossible. Réessayez.',
    'Unable to send. Try again.',
    'Nou pa ka voye mesaj la. Eseye ankò.'
  ],
  'title': [
    'Chat service client',
    'Customer support chat',
    'Chat sèvis kliyan'
  ],
  'subscriptionTitle': [
    'Besoin d’aide pour vous abonner ?',
    'Need help subscribing?',
    'Bezwen èd pou abònman an?'
  ],
  'subscriptionBody': [
    'Échangez directement avec l’équipe CHOLOTO avant d’envoyer votre paiement.',
    'Chat directly with the CHOLOTO team before sending your payment.',
    'Pale dirèkteman ak ekip CHOLOTO a anvan ou voye peman an.'
  ],
  'open': ['Ouvrir le chat', 'Open chat', 'Ouvri chat la'],
  'intro': [
    'Posez vos questions sur le prix, le paiement ou l’activation VIP. Un administrateur vous répondra ici.',
    'Ask about pricing, payment, or VIP activation. An administrator will reply here.',
    'Poze kesyon sou pri, peman oswa aktivasyon VIP. Yon administratè ap reponn ou isit la.'
  ],
  'responseTime': [
    'Réponse habituelle sous 24 heures ouvrables',
    'Usually replies within 24 business hours',
    'Nou reponn anjeneral nan 24 èdtan ouvrab'
  ],
  'retention': [
    'Sans activité, la conversation est conservée 60 jours si elle attend notre réponse. Sinon, le délai est de 15 jours.',
    'Inactive conversations are kept for 60 days when awaiting our reply, or 15 days otherwise.',
    'Si pa gen aktivite, nou kenbe konvèsasyon an pou 60 jou si l ap tann repons nou. Sinon, nou kenbe l pou 15 jou.'
  ],
  'sendPaymentProof': [
    'Envoyer une preuve de paiement',
    'Send payment proof',
    'Voye yon prèv peman'
  ],
  'emptyTitle': [
    'Démarrez la conversation',
    'Start the conversation',
    'Kòmanse konvèsasyon an'
  ],
  'emptyBody': [
    'Écrivez votre question ci-dessous. Votre message restera disponible dans l’application.',
    'Write your question below. Your message will remain available in the app.',
    'Ekri kesyon ou anba a. Mesaj ou a ap rete disponib nan aplikasyon an.'
  ],
  'hint': [
    'Votre question sur l’abonnement…',
    'Your subscription question…',
    'Kesyon ou sou abònman an…'
  ],
  'audioMessage': ['Note vocale', 'Voice message', 'Nòt vokal'],
  'recordAudio': [
    'Enregistrer une note vocale (30 s max.)',
    'Record a voice message (max. 30 s)',
    'Anrejistre yon nòt vokal (30 s maksimòm)'
  ],
  'recording': ['Enregistrement…', 'Recording…', 'N ap anrejistre…'],
  'stopAudio': [
    'Arrêter l’enregistrement',
    'Stop recording',
    'Sispann anrejistreman an'
  ],
  'removeAudio': [
    'Supprimer la note vocale',
    'Delete voice message',
    'Efase nòt vokal la'
  ],
  'playAudio': [
    'Écouter la note vocale',
    'Play voice message',
    'Koute nòt vokal la'
  ],
  'pauseAudio': ['Mettre en pause', 'Pause', 'Mete sou poz'],
  'audioPermission': [
    'Autorisez le microphone dans les réglages de l’application ou du navigateur.',
    'Allow microphone access in your app or browser settings.',
    'Bay mikwofòn nan pèmisyon nan paramèt aplikasyon an oswa navigatè a.'
  ],
  'audioError': [
    'Enregistrement impossible. Vérifiez le microphone puis réessayez.',
    'Unable to record. Check your microphone and try again.',
    'Nou pa ka anrejistre. Verifye mikwofòn nan epi eseye ankò.'
  ],
  'audioLoadError': [
    'Lecture impossible. Vérifiez votre connexion puis réessayez.',
    'Unable to play. Check your connection and try again.',
    'Nou pa ka jwe nòt la. Verifye koneksyon ou epi eseye ankò.'
  ],
  'send': ['Envoyer', 'Send', 'Voye'],
  'sending': ['Envoi…', 'Sending…', 'N ap voye…'],
  'attachImage': ['Ajouter une image', 'Attach an image', 'Ajoute yon imaj'],
  'removeImage': ['Retirer l’image', 'Remove image', 'Retire imaj la'],
  'selectedImage': ['Image sélectionnée', 'Selected image', 'Imaj ki chwazi a'],
  'imageMessage': ['Photo', 'Photo', 'Foto'],
  'messageImage': [
    'Image jointe au message',
    'Image attached to the message',
    'Imaj ki tache ak mesaj la'
  ],
  'openImage': ['Ouvrir l’image', 'Open image', 'Ouvri imaj la'],
  'close': ['Fermer', 'Close', 'Fèmen'],
  'imageError': [
    'Cette image ne peut pas être ajoutée. Choisissez un fichier JPEG ou PNG valide.',
    'This image cannot be attached. Choose a valid JPEG or PNG file.',
    'Nou pa ka ajoute imaj sa a. Chwazi yon fichye JPEG oswa PNG ki valid.'
  ],
  'imageLoadError': [
    'Impossible de charger l’image.',
    'Unable to load the image.',
    'Nou pa ka chaje imaj la.'
  ],
  'admin': ['Équipe CHOLOTO', 'CHOLOTO team', 'Ekip CHOLOTO'],
  'you': ['Vous', 'You', 'Ou'],
  'error': [
    'Impossible de charger la conversation. Vérifiez votre connexion puis réessayez.',
    'Unable to load the conversation. Check your connection and try again.',
    'Nou pa ka chaje konvèsasyon an. Verifye koneksyon ou epi eseye ankò.'
  ],
  'sendError': [
    'Message non envoyé. Vérifiez votre connexion puis réessayez.',
    'Message not sent. Check your connection and try again.',
    'Mesaj la pa voye. Verifye koneksyon ou epi eseye ankò.'
  ],
  'retry': ['Réessayer', 'Retry', 'Eseye ankò'],
  'signin': [
    'Connectez-vous pour discuter avec le service client dans l’application.',
    'Sign in to chat with customer support in the app.',
    'Konekte pou pale ak sèvis kliyan nan aplikasyon an.'
  ],
  'phoneOptionalLabel': [
    'Téléphone (facultatif)',
    'Phone (optional)',
    'Telefòn (opsyonèl)'
  ],
  'phoneOptionalHint': [
    'Ex. +509 37 00 00 00',
    'E.g. +509 37 00 00 00',
    'Eg. +509 37 00 00 00'
  ],
  'phoneMessageLabel': ['Téléphone', 'Phone', 'Telefòn'],
  'emailFallback': ['Écrire par e-mail', 'Write by email', 'Ekri pa imèl'],
};

String supportMessageCountText(BuildContext context, int count) {
  final localizations = FFLocalizations.of(context);
  if (count == 1) {
    return localizations.getVariableText(
      frText: '1 nouveau message',
      enText: '1 new message',
      crText: '1 nouvo mesaj',
    );
  }
  return localizations.getVariableText(
    frText: '$count nouveaux messages',
    enText: '$count new messages',
    crText: '$count nouvo mesaj',
  );
}

bool isSupportAudioPlaceholder(String text) =>
    _supportLabels['audioMessage']!.contains(text);
