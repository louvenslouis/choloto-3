import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'eclat_painter.dart';
import 'home_header_actions.dart';
import 'page_header_app_bar.dart';

class HomePageScaffold extends StatelessWidget {
  const HomePageScaffold({
    super.key,
    this.scaffoldKey,
    required this.inTabShell,
    required this.support,
    required this.sections,
  });

  final GlobalKey<ScaffoldState>? scaffoldKey;
  final bool inTabShell;
  final HomeSupportFab support;
  final List<Widget> sections;

  // Leaves room for the floating support button beside the grid on large screens.
  static const maxContentWidth = 1248.0;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final spacing = tokens.spacing;
    final showHeader =
        !inTabShell || MediaQuery.sizeOf(context).width < kBreakpointMedium;
    final sideInset = showHeader ? spacing.md : spacing.lg;
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: tokens.background.home,
        floatingActionButton: showHeader ? null : support,
        body: DecoratedBox(
          key: const ValueKey('home-background-gradient'),
          decoration: BoxDecoration(gradient: tokens.background.homeGradient),
          child: CustomPaint(
            painter: EclatPainter(theme, EclatSurface.sky),
            child: SafeArea(
              top: false,
              child: CustomScrollView(
                slivers: [
                  if (showHeader)
                    SliverAppBar(
                      pinned: true,
                      toolbarHeight: kToolbarHeight,
                      backgroundColor: WidgetStateColor.resolveWith((states) =>
                          states.contains(WidgetState.scrolledUnder)
                              ? tokens.background.home
                              : tokens.background.home.withValues(alpha: 0)),
                      surfaceTintColor: tokens.background.home,
                      flexibleSpace: const PageHeaderBackdrop(),
                      automaticallyImplyLeading: false,
                      titleSpacing: sideInset,
                      title: const HomeHeaderBrand(),
                      actions: [
                        HomeHeaderActions.navigation(context),
                        SizedBox(width: spacing.sm),
                        Center(child: support),
                        SizedBox(width: sideInset),
                      ],
                      centerTitle: false,
                      elevation: 0,
                      scrolledUnderElevation: 0,
                    ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                        sideInset,
                        showHeader ? spacing.xs : spacing.md,
                        sideInset,
                        showHeader ? spacing.lg : spacing.xl * 2 + spacing.lg),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                          child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(maxWidth: maxContentWidth),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children:
                              sections.divide(SizedBox(height: spacing.md)),
                        ),
                      )),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
