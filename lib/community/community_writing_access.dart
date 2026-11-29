import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import '/flutter_flow/nav/nav.dart';
import '/settings/authentification/authentification_widget.dart';

/// Both editing sheets follow the same member session as the app router.
class CommunityWritingAccess extends StatelessWidget {
  const CommunityWritingAccess({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final session = AppStateNotifier.instance;
    return ListenableBuilder(
      listenable: session,
      child: child,
      builder: (context, editor) {
        if (session.loggedIn) return editor!;
        final theme = FlutterFlowTheme.of(context);
        return SafeArea(
          top: false,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              textStyle: theme.labelLarge,
              foregroundColor: theme.primary,
              minimumSize: const Size(
                  kMinInteractiveDimension, kMinInteractiveDimension),
            ),
            onPressed: () {
              final router = GoRouter.of(context);
              Navigator.pop(context);
              router.pushNamed(AuthentificationWidget.routeName);
            },
            icon: const Icon(Icons.login_rounded),
            label: Text(FFLocalizations.of(context).getText('ach_sign_in')),
          ),
        );
      },
    );
  }
}
