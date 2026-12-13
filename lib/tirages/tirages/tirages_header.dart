import 'package:flutter/material.dart';

import '/components/illustrated_page_header.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import '/services/interface_sounds.dart';
import '/services/startup_images.dart';

class TiragesHeader extends StatelessWidget {
  const TiragesHeader({
    super.key,
    required this.inset,
    required this.onRefresh,
    required this.loading,
  });

  final VoidCallback onRefresh;
  final double inset;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);

    return IllustratedPageHeader(
      key: const ValueKey('tirages-header'),
      asset: StartupImages.ticket,
      inset: inset,
      title: strings.getText('hfwdp6xo'),
      action: Tooltip(
        message: strings.getText('home_draw_refresh'),
        child: FlutterFlowIconButton(
          key: const ValueKey('tirages-refresh'),
          buttonSize: kMinInteractiveDimension,
          borderRadius: tokens.radius.full,
          disabledIconColor: tokens.home.mutedText.withValues(alpha: .45),
          hoverColor: tokens.home.surface.colors.first,
          hoverIconColor: theme.primaryText,
          focusBorderSide: BorderSide(color: theme.primary, width: 2),
          focusBorderRadius: BorderRadius.circular(tokens.radius.full),
          icon: Icon(Icons.refresh_rounded,
              size: 18, color: tokens.home.mutedText),
          onPressed: loading
              ? null
              : () {
                  InterfaceSounds.play(context, InterfaceCue.tab);
                  onRefresh();
                },
        ),
      ),
    );
  }
}
