import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/components/cross_poster_heading.dart';
import '/components/cross_poster_surface.dart';
import '/components/page_header_app_bar.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';

class CroixPageScaffold extends StatelessWidget {
  const CroixPageScaffold({
    super.key,
    required this.title,
    required this.onBack,
    required this.body,
  });

  static const contentWidth = 500.0;
  final String title;
  final VoidCallback onBack;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final spacing = tokens.spacing;
    final header = Row(children: [
      Tooltip(
        message: FFLocalizations.of(context).getVariableText(
            frText: 'Retour', enText: 'Back', crText: 'Retounen'),
        child: FlutterFlowIconButton(
          buttonSize: kMinInteractiveDimension,
          borderRadius: tokens.radius.full,
          hoverColor: tokens.home.surface.colors.first,
          focusBorderSide: BorderSide(color: theme.primary, width: 2),
          focusBorderRadius: BorderRadius.circular(tokens.radius.full),
          icon: Icon(Icons.arrow_back_rounded, color: theme.primaryText),
          onPressed: onBack,
        ),
      ),
      Expanded(
        child: Semantics(
          header: true,
          namesRoute: true,
          child: Text(title, style: tokens.vip.typography.heading(22)),
        ),
      ),
    ]);
    return Scaffold(
      backgroundColor: tokens.background.home,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: tokens.background.homeGradient),
        child: Column(
          children: [
            // The history title can wrap onto several lines at large text sizes.
            Stack(children: [
              const Positioned.fill(child: PageHeaderBackdrop()),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: spacing.md, vertical: spacing.xs),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: contentWidth),
                      child: header,
                    ),
                  ),
                ),
              ),
            ]),
            Expanded(child: SafeArea(top: false, child: body)),
          ],
        ),
      ),
    );
  }
}

class CroixPageLayout extends StatelessWidget {
  const CroixPageLayout(
      {super.key,
      required this.child,
      this.action,
      this.onBack,
      this.onHistory});

  final Widget child;
  final Widget? action;
  final VoidCallback? onBack;
  final VoidCallback? onHistory;

  @override
  Widget build(BuildContext context) {
    final spacing = FlutterFlowTheme.of(context).designToken.spacing;
    return CroixPageScaffold(
      title: FFLocalizations.of(context).getText('afym167o'),
      onBack: onBack ?? context.safePop,
      body: LayoutBuilder(builder: (context, viewport) {
        final vertical = viewport.maxHeight < 600 ? spacing.sm : spacing.md;
        return SingleChildScrollView(
          padding:
              EdgeInsets.symmetric(horizontal: spacing.md, vertical: vertical),
          child: ConstrainedBox(
            constraints: BoxConstraints(
                minHeight: math.max(0, viewport.maxHeight - vertical * 2)),
            child: Align(
              alignment: const Alignment(0, -.46),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                    maxWidth: CroixPageScaffold.contentWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: vertical,
                  children: [
                    child,
                    if (action != null || onHistory != null) _actions(context),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _actions(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final spacing = tokens.spacing;
    final share = action;
    if (onHistory == null) return Center(child: share);
    final history = OutlinedButton.icon(
      onPressed: onHistory,
      icon: Icon(Icons.history_rounded, size: 20, color: theme.primary),
      label: Text(FFLocalizations.of(context).getText('croix_history_title'),
          textAlign: TextAlign.center),
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.primaryText,
        backgroundColor: tokens.home.surface.colors.last,
        side: BorderSide(color: tokens.home.edge),
        shape: const StadiumBorder(),
        textStyle: tokens.vip.typography.action.copyWith(fontSize: 15),
        padding: EdgeInsets.all(spacing.sm),
        minimumSize: const Size(0, kMinInteractiveDimension),
      ),
    );
    if (share == null) return history;
    return LayoutBuilder(builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
      if (constraints.maxWidth >= CroixPageScaffold.contentWidth * scale) {
        return Row(spacing: spacing.sm, children: [
          share,
          Expanded(child: history),
        ]);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: spacing.sm,
        children: [share, history],
      );
    });
  }
}

class CroixStatusCard extends StatelessWidget {
  const CroixStatusCard({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    return CrossPosterSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CrossPosterHeading(),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 180),
            child: Padding(
              padding: EdgeInsets.all(tokens.spacing.lg),
              child: Center(
                  child: child ??
                      CircularProgressIndicator(color: theme.onPrimary)),
            ),
          ),
        ],
      ),
    );
  }
}
