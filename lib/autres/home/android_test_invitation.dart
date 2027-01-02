import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/internationalization.dart';
import 'android_test_art.dart';

final _optIn =
    Uri.https('play.google.com', '/apps/testing/com.mycompany.choloto');

// Google Play manages eligibility and opt-in. Never ship the tester list.
class AndroidTestInvitation {
  AndroidTestInvitation(this._prefs, String uid) : _key = 'play.alpha.$uid';

  final SharedPreferences _prefs;
  final String _key;

  bool isDue(String? email, DateTime now) {
    if (email == null || !email.trim().toLowerCase().endsWith('@gmail.com')) {
      return false;
    }
    final next = _prefs.get(_key);
    return next == null || (next is int && now.millisecondsSinceEpoch >= next);
  }

  Future<void> show(BuildContext context,
      {Future<bool> Function(Uri)? open}) async {
    if (!TickerMode.valuesOf(context).enabled ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final opened = await showDialog<bool>(
      context: context,
      barrierColor:
          FlutterFlowTheme.of(context).primaryBackground.withValues(alpha: .78),
      builder: (_) => AndroidTestDialog(open: open ?? launchUrl),
    );
    try {
      if (opened == true) {
        await _prefs.setBool(_key, true);
      } else {
        await _prefs.setInt(_key,
            DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch);
      }
    } catch (_) {
      // Browsing with storage blocked must not interrupt the home screen.
    }
  }
}

class AndroidTestDialog extends StatefulWidget {
  const AndroidTestDialog({super.key, required this.open});

  final Future<bool> Function(Uri) open;

  @override
  State<AndroidTestDialog> createState() => _AndroidTestDialogState();
}

class _AndroidTestDialogState extends State<AndroidTestDialog> {
  bool _failed = false;

  Future<void> _join() async {
    // Launch within the original tap so the browser can open Google Play.
    try {
      if (await widget.open(_optIn)) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop(true);
        }
        return;
      }
    } catch (_) {
      // Keep both retry and dismissal available if opening Play fails.
    }
    if (mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final spacing = tokens.spacing;
    final strings = FFLocalizations.of(context);
    return Dialog(
      backgroundColor: theme.primaryBackground,
      elevation: 0,
      insetPadding: EdgeInsets.all(spacing.md),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radius.md)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: DecoratedBox(
          decoration: tokens.home.eclatPanel,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
                spacing.md, spacing.xs, spacing.md, spacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AndroidTestArt(),
                SizedBox(height: spacing.sm),
                Text(strings.getText('play_test_title'),
                    textAlign: TextAlign.center, style: theme.headlineSmall),
                if (_failed) ...[
                  SizedBox(height: spacing.sm),
                  Semantics(
                    liveRegion: true,
                    child: Text(strings.getText('play_test_open_failed'),
                        textAlign: TextAlign.center, style: theme.bodyMedium),
                  ),
                ],
                SizedBox(height: spacing.lg),
                FFButtonWidget(
                  key: const ValueKey('play-test-join'),
                  onPressed: _join,
                  icon: FaIcon(FontAwesomeIcons.googlePlay,
                      size: 20, color: theme.onPrimary),
                  text: strings.getText('play_test_join'),
                  options: FFButtonOptions(
                    width: double.infinity,
                    height: kMinInteractiveDimension,
                    maxLines: 2,
                    color: theme.primary,
                    textAlign: TextAlign.center,
                    textStyle: theme.titleSmall.override(
                        color: theme.onPrimary, fontWeight: FontWeight.w700),
                    elevation: 0,
                    borderRadius: BorderRadius.circular(tokens.radius.full),
                  ),
                ),
                SizedBox(height: spacing.xs),
                TextButton(
                  key: const ValueKey('play-test-later'),
                  onPressed: () => Navigator.of(context).pop(false),
                  style: TextButton.styleFrom(
                    minimumSize:
                        const Size.fromHeight(kMinInteractiveDimension),
                    foregroundColor: tokens.home.mutedText,
                    textStyle: theme.labelLarge,
                  ),
                  child: Text(strings
                      .getText('subscription_expiration_reminder_later')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
