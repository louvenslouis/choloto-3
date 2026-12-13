import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/interface_sounds.dart';
import '/services/startup_images.dart';
import 'eclat_painter.dart';
import 'home_feature_card.dart';
import 'home_shortcuts.dart';

class HomeFeatureSection extends StatelessWidget {
  const HomeFeatureSection({
    super.key,
    this.stories,
    required this.draws,
    required this.onViewResults,
    required this.onVip,
    required this.onChance,
    required this.onVideo,
    required this.onSaints,
    required this.onTchala,
    required this.onHistory,
  });

  final Widget? stories;
  final Widget draws;
  final VoidCallback onViewResults;
  final VoidCallback onVip;
  final VoidCallback onChance;
  final VoidCallback onVideo;
  final VoidCallback onSaints;
  final VoidCallback onTchala;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final strings = FFLocalizations.of(context);
    final spacing = FlutterFlowTheme.of(context).designToken.spacing;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      // Keep enough room for the landscape gold cards and the VIP headline.
      const minGoldColumn = 248.0;
      const minVipColumn = 392.0;
      final columnScale = math.max(1.0, scale);
      final desktopGap = width >= 960 ? spacing.lg : spacing.md;
      final available = width - desktopGap;
      final wide = available >= (minGoldColumn + minVipColumn) * columnScale;
      final gap = wide ? desktopGap : spacing.sm + spacing.xs;
      final heroWidth = wide
          ? math.min(available * .65, available - minGoldColumn * columnScale)
          : width;
      final heroHeight = wide
          ? (heroWidth * .52).clamp(220.0, 364.0)
          : (heroWidth * .43).clamp(142.0, 200.0);
      final tileHeight =
          wide ? (heroHeight - gap) / 2 : (width * .26).clamp(96.0, 134.0);
      final hero = _VipHero(height: heroHeight, onTap: onVip);
      final latestDraws = HomeFeatureCard(
        semanticId: 'draws',
        tone: HomeFeatureTone.draws,
        title: strings.getText('home_latest_draws'),
        assetPath: StartupImages.ticket,
        minHeight: tileHeight,
        onTap: onViewResults,
      );
      final chance = HomeFeatureCard(
        semanticId: 'chance',
        tone: HomeFeatureTone.chance,
        title: strings.getText('afym167o'),
        assetPath: StartupImages.cross,
        minHeight: tileHeight,
        onTap: onChance,
      );
      final shortcuts = HomeShortcuts(
        wide: wide,
        onVideo: onVideo,
        onSaints: onSaints,
        onTchala: onTchala,
        onHistory: onHistory,
      );

      Widget split(Widget leading, Widget trailing) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: heroWidth, child: leading),
              SizedBox(width: gap),
              Expanded(child: trailing),
            ],
          );
      return Column(
        key: ValueKey(
            wide ? 'home-feature-wide-layout' : 'home-feature-mobile-layout'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stories != null) ...[
            stories!,
            SizedBox(height: wide ? spacing.xl : spacing.md + spacing.xs),
          ],
          if (wide) ...[
            split(hero,
                Column(children: [latestDraws, SizedBox(height: gap), chance])),
            SizedBox(height: spacing.xl),
            split(draws, shortcuts),
          ] else ...[
            hero,
            // The medal ribbons and the ticket both extend into this gap.
            SizedBox(height: spacing.lg + spacing.xs),
            if (width / scale < 255) ...[
              latestDraws,
              SizedBox(height: gap),
              chance,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: latestDraws),
                  SizedBox(width: gap),
                  Expanded(child: chance),
                ],
              ),
            SizedBox(height: spacing.md),
            draws,
            SizedBox(height: spacing.md),
            shortcuts,
          ],
        ],
      );
    });
  }
}

class _VipHero extends StatefulWidget {
  const _VipHero({required this.height, required this.onTap});

  final double height;
  final VoidCallback onTap;

  @override
  State<_VipHero> createState() => _VipHeroState();
}

class _VipHeroState extends State<_VipHero> with TickerProviderStateMixin {
  late final AnimationController _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  final _aim = ValueNotifier(Offset.zero);
  Offset _releaseFrom = Offset.zero;
  late final AnimationController _release = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  )..addListener(() {
      _aim.value =
          _releaseFrom * (1 - Curves.easeOutCubic.transform(_release.value));
    });

  void _open() {
    InterfaceSounds.play(context, InterfaceCue.vip);
    widget.onTap();
  }

  bool get _canTilt =>
      !MediaQuery.disableAnimationsOf(context) &&
      TickerMode.valuesOf(context).enabled;

  void _track(PointerEvent event) {
    if (!_canTilt) return;
    final size = context.size;
    if (size == null || size.isEmpty) return;
    _release.stop();
    _aim.value = Offset(
      (2 * event.localPosition.dx / size.width - 1).clamp(-1.0, 1.0),
      (2 * event.localPosition.dy / size.height - 1).clamp(-1.0, 1.0),
    );
  }

  void _rest(PointerEvent event) {
    if (_aim.value == Offset.zero || _release.isAnimating) return;
    _releaseFrom = _aim.value;
    _release.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_canTilt) {
      _release.stop();
      _aim.value = Offset.zero;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _light.value = 1;
    } else if (!TickerMode.valuesOf(context).enabled) {
      _light.stop();
    } else if (!_light.isCompleted && !_light.isAnimating) {
      _light.forward();
    }
  }

  @override
  void dispose() {
    _release.dispose();
    _aim.dispose();
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);
    final title = strings.getText('covzb0rd');
    final action = strings.getText('home_open_vip');
    final radius = BorderRadius.circular(tokens.radius.lg);
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      // A larger text preference moves the medal above the copy, without
      // fitting the type back down below the chosen scale.
      final stacked =
          width < 260 || MediaQuery.textScalerOf(context).scale(21) > 23;
      final artHeight = stacked
          ? math.min(width * .50, 180.0)
          : math.min(widget.height * 1.14, width * .575);
      final artWidth = artHeight * 1189 / 1323;
      final artRight = width * .018;
      final artTop = -artHeight * .078;
      final copy = _VipHeading(
          title: title,
          action: action,
          width: width,
          artInset: stacked ? artHeight * .94 : 0);
      return Semantics(
        button: true,
        label: '$title. $action',
        onTap: _open,
        excludeSemantics: true,
        child: MouseRegion(
          onExit: _rest,
          child: Listener(
            onPointerHover: _track,
            onPointerDown: _track,
            onPointerMove: _track,
            onPointerUp: _rest,
            onPointerCancel: _rest,
            child: ValueListenableBuilder<Offset>(
              valueListenable: _aim,
              builder: (context, aim, child) => Transform(
                key: const ValueKey('home-vip-tilt'),
                alignment: Alignment.center,
                transformHitTests: false,
                transform: aim == Offset.zero
                    ? Matrix4.identity()
                    : (Matrix4.identity()
                      ..setEntry(3, 2, .001)
                      ..rotateX(-aim.dy * .055)
                      ..rotateY(aim.dx * .055)),
                child: child,
              ),
              child: Stack(
                key: const ValueKey('home-vip-hero'),
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: tokens.home.vipAmethyst,
                        image: DecorationImage(
                          image: const AssetImage(
                              'assets/images/home/amethyst.webp'),
                          colorFilter: ColorFilter.mode(
                              theme.onPrimary.withValues(alpha: .24),
                              BlendMode.srcATop),
                          fit: BoxFit.cover,
                        ),
                        borderRadius: radius,
                        border: Border.all(
                            color: tokens.home.amethystGlow
                                .withValues(alpha: .62)),
                        boxShadow: [tokens.shadow.md, tokens.shadow.medalGlow],
                      ),
                      child: ClipRRect(
                        borderRadius: radius,
                        child: Stack(fit: StackFit.expand, children: [
                          RepaintBoundary(
                              child: CustomPaint(
                                  painter:
                                      EclatPainter(theme, EclatSurface.vip))),
                          CustomPaint(
                            key: const ValueKey('home-vip-light-sweep'),
                            painter: _VipLightSweep(
                                _light, tokens.home.amethystGlow),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  Positioned(
                    right: artRight,
                    top: artTop,
                    width: artWidth,
                    height: artHeight,
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _light,
                        child: ValueListenableBuilder<Offset>(
                          valueListenable: _aim,
                          builder: (context, aim, _) => HomeRaisedArtwork(
                            lightDirection: aim,
                            asset: StartupImages.medal,
                            imageKey: const ValueKey('home-vip-medal'),
                            width: artWidth,
                            fallback: Icons.workspace_premium_rounded,
                            foreground: tokens.vip.goldLight,
                          ),
                        ),
                        builder: (context, child) {
                          final lift =
                              const Interval(0, .7, curve: Curves.easeOutCubic)
                                  .transform(_light.value);
                          final tilt =
                              const Interval(0, .74, curve: Curves.easeOutBack)
                                  .transform(_light.value);
                          return Transform(
                            key: const ValueKey('home-vip-medal-motion'),
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..translateByDouble(
                                  0, artHeight * .10 * (1 - lift), 0, 1)
                              ..rotateZ(.105 - .24 * (1 - tilt))
                              ..scaleByDouble(
                                  .85 + .15 * tilt, .85 + .15 * tilt, 1, 1),
                            child: child,
                          );
                        },
                      ),
                    ),
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      key: const ValueKey('home-open-vip'),
                      enableFeedback: false,
                      borderRadius: radius,
                      splashColor: theme.onDecorative.withValues(alpha: .08),
                      onTap: _open,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: widget.height),
                        child: Align(
                            heightFactor: 1,
                            alignment: Alignment.centerLeft,
                            child: copy),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _VipHeading extends StatelessWidget {
  const _VipHeading(
      {required this.title,
      required this.action,
      required this.width,
      required this.artInset});
  final String title;
  final String action;
  final double width;
  final double artInset;
  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final spacing = tokens.spacing;
    final foil = tokens.home.foil;
    final large = width >= 495;
    final stacked = artInset > 0;
    final words = title.split(' ');
    final mark =
        words.firstWhere((word) => word == 'VIP', orElse: () => words.last);
    final caption = words.where((word) => word != mark).join(' ');
    final tiny = width < 320;
    final scale =
        large ? (width / 380).clamp(1.1, 2.1) : (width / 358).clamp(.82, 1.24);
    final face = theme.displayLarge.copyWith(
        color: theme.onDecorative,
        fontSize: scale * 68,
        fontWeight: FontWeight.w900,
        height: .98,
        letterSpacing: -2.45 * scale,
        fontVariations: const [
          FontVariation.width(114),
          FontVariation.slant(-10),
          FontVariation.weight(950)
        ]);
    final acronym = FittedBox(
        fit: BoxFit.scaleDown,
        child: Stack(clipBehavior: Clip.none, children: [
          Transform.translate(
              offset: Offset(0, 2 * scale),
              child: Text(mark,
                  style: face.copyWith(color: foil.last, shadows: [
                    Shadow(
                        color: theme.onPrimary.withValues(alpha: .40),
                        offset: Offset(0, scale * 2),
                        blurRadius: scale * 3)
                  ]))),
          ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (rect) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [foil[0], foil[1], foil[2], foil[3], foil[1]],
                  stops: const [.12, .40, .56, .75, .89]).createShader(rect),
              child: Text(mark, style: face))
        ]));
    final label = Text(caption,
        style: theme.headlineSmall.copyWith(
            fontSize: 21 * scale,
            fontWeight: FontWeight.w800,
            color: theme.onDecorative,
            letterSpacing: -.48 * scale,
            height: 1.0));
    final markFirst = title.startsWith(mark);
    final button = DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(tokens.radius.full),
            border: Border.all(color: foil[1], width: 1),
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [foil[1], foil[2], theme.primary],
                stops: const [0, .44, 1]),
            boxShadow: [tokens.shadow.goldEdge(scale), tokens.shadow.md]),
        child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: tiny ? 10 : spacing.md * scale,
                vertical: spacing.sm * scale),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                  child: Text(action,
                      style: theme.titleSmall.copyWith(
                          height: 1.1,
                          color: theme.onPrimary,
                          fontSize: math.max(12.0, 13 * scale),
                          fontWeight: FontWeight.w800))),
              SizedBox(width: spacing.xs * scale),
              Icon(Icons.north_east_rounded,
                  size: 16 * scale, color: theme.onPrimary)
            ])));
    return Padding(
        padding: EdgeInsets.only(
            left: (tiny ? 14 : 20) * scale,
            top: spacing.sm + artInset,
            right: stacked ? spacing.md : 0,
            bottom: spacing.sm + 2),
        child: ConstrainedBox(
            constraints:
                BoxConstraints(maxWidth: stacked ? width : width * .48),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!markFirst) label,
                  acronym,
                  if (markFirst) label,
                  SizedBox(height: (markFirst ? 10 : 8) * scale),
                  button
                ])));
  }
}

/// A single soft studio light crosses the amethyst, leaving the texture still.
class _VipLightSweep extends CustomPainter {
  _VipLightSweep(this.progress, this.tint) : super(repaint: progress);

  final Animation<double> progress;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress.value <= 0 || progress.value >= 1) return;
    final center = (size.width * 1.7 * progress.value) - size.width * .35;
    final beam = Rect.fromLTWH(
        center - size.width * .18, 0, size.width * .36, size.height);
    canvas.save();
    canvas.skew(-.30, 0);
    canvas.drawRect(
      beam,
      Paint()
        ..shader = LinearGradient(
          colors: [
            tint.withValues(alpha: 0),
            tint.withValues(alpha: .23),
            tint.withValues(alpha: 0),
          ],
        ).createShader(beam),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_VipLightSweep oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.tint != tint;
}
