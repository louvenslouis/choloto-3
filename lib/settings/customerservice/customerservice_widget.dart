import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '/components/page_header_app_bar.dart';
import '/auth/firebase_auth/auth_util.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/payments/payment_requests_widget.dart';
import '/payments/payment_request.dart';
import '/support/support_chat_view.dart';
import '/support/support_bot_repository.dart';
import '/support/support_bot.dart';
import '/settings/authentification/authentification_widget.dart';
import '/support/support_conversation.dart';
import '/support/support_guest_session.dart';
import '/support/support_text.dart';
import '/support/support_audio.dart';
import 'package:uuid/uuid.dart';

class CustomerserviceWidget extends StatefulWidget {
  const CustomerserviceWidget({
    super.key,
    this.repository,
    this.guestIdLoader,
  });

  static String routeName = 'customerservice';
  static String routePath = '/customerservice';

  final SupportConversationRepository? repository;
  final Future<String> Function()? guestIdLoader;

  @override
  State<CustomerserviceWidget> createState() => _CustomerserviceWidgetState();
}

class _CustomerserviceWidgetState extends State<CustomerserviceWidget> {
  late final SupportConversationRepository _repository =
      widget.repository ?? SupportConversationRepository();
  late final Future<String> _guestId =
      (widget.guestIdLoader ?? GuestSupportSession.loadOrCreateId)();

  late final Stream<SupportBotConfig> _botConfig =
      SupportBotRepository(firestore: _repository.db).watch();

  final List<String> _botPath = [];
  String? _paymentUser;
  Stream<List<PaymentRequest>>? _paymentRequests;

  Stream<List<PaymentRequest>>? _watchPayments(String uid, bool guest) {
    if (guest || !loggedIn || currentUserIsAnonymous) {
      _paymentUser = null;
      _paymentRequests = null;
      return null;
    }
    if (_paymentUser != uid) {
      _paymentUser = uid;
      _paymentRequests = PaymentRequestRepository(firestore: _repository.db)
          .watch(userUid: uid);
    }
    return _paymentRequests;
  }

  SupportAudio? _pendingAudio;
  String? _pendingAudioText;
  String? _pendingAudioConversation;
  String? _pendingAudioId;

  Future<void> _sendAudio(String conversationId, bool guest, String text,
      SupportAudio audio) async {
    if (!identical(_pendingAudio, audio) ||
        _pendingAudioText != text ||
        _pendingAudioConversation != conversationId) {
      _pendingAudio = audio;
      _pendingAudioText = text;
      _pendingAudioConversation = conversationId;
      _pendingAudioId = const Uuid().v4();
    }
    if (guest) {
      await _repository.sendGuestMessage(
          guestId: conversationId,
          text: text,
          audio: audio,
          messageId: _pendingAudioId);
    } else {
      await _repository.sendUserMessage(
          userUid: conversationId,
          userEmail: currentUserEmail,
          userDisplayName: currentUserDisplayName,
          text: text,
          audio: audio,
          messageId: _pendingAudioId);
    }
    _pendingAudio = null;
    _pendingAudioId = null;
  }

  Widget _chat({
    required String conversationId,
    required bool guestWithoutAuth,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: SupportChatView(
          key: ValueKey('$conversationId-$guestWithoutAuth'),
          botConfig: _botConfig,
          paymentRequests: _watchPayments(conversationId, guestWithoutAuth),
          botPath: _botPath,
          isSignedIn: loggedIn && !currentUserIsAnonymous,
          onSignIn: () => context.pushNamed(AuthentificationWidget.routeName),
          messages: guestWithoutAuth
              ? _repository.watchGuestMessages(conversationId)
              : _repository.watchMessages(conversationId),
          onSend: (text, image) => guestWithoutAuth
              ? _repository.sendGuestMessage(
                  guestId: conversationId,
                  text: text,
                  image: image,
                )
              : _repository.sendUserMessage(
                  userUid: conversationId,
                  userEmail: currentUserEmail,
                  userDisplayName: currentUserDisplayName,
                  text: text,
                  image: image,
                ),
          onSendAudio: (text, audio) =>
              _sendAudio(conversationId, guestWithoutAuth, text, audio),
          saveReceipt: guestWithoutAuth
              ? null
              : (transactionId) async {
                  final bytes = await _repository.loadReceipt(transactionId);
                  if (!mounted || currentUserUid != conversationId) return;
                  final code =
                      transactionId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
                  await FilePicker.platform.saveFile(
                    fileName: 'recu_choloto_CH-$code.pdf',
                    type: FileType.custom,
                    allowedExtensions: ['pdf'],
                    bytes: bytes,
                  );
                },
          loadAudio: (messageId) => _repository.loadMessageAudio(
              conversationId: conversationId, messageId: messageId),
          loadImage: (messageId) => _repository.loadMessageImage(
            conversationId: conversationId,
            messageId: messageId,
          ),
          showOptionalPhoneOnFirstMessage:
              guestWithoutAuth || currentUserIsAnonymous,
          onPaymentProof: loggedIn
              ? () => context.pushNamed(PaymentRequestsWidget.routeName)
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: PageHeaderAppBar(
        automaticallyImplyLeading: false,
        leading: FlutterFlowIconButton(
          borderRadius: theme.designToken.radius.sm,
          buttonSize: 40,
          icon: Icon(Icons.arrow_back_rounded,
              color: theme.primaryText, size: 24),
          onPressed: context.safePop,
        ),
        title: Text(supportText(context, 'title'), style: theme.titleLarge),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: AuthUserStreamWidget(
          builder: (context) {
            if (hasFirebaseSession && currentUserUid.isNotEmpty) {
              return _chat(
                conversationId: currentUserUid,
                guestWithoutAuth: false,
              );
            }
            return FutureBuilder<String>(
              future: _guestId,
              builder: (context, snapshot) {
                final guestId = snapshot.data;
                if (guestId == null) {
                  return Center(
                    child: CircularProgressIndicator(color: theme.primary),
                  );
                }
                return _chat(
                  conversationId: guestId,
                  guestWithoutAuth: true,
                );
              },
            );
          },
        ),
      ),
    );
  }
}
