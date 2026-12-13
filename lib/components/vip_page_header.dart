import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import 'eclat_painter.dart';
import 'home_feature_card.dart';

class VipPageHeader extends StatelessWidget {
  const VipPageHeader({
    super.key,
    required this.avatar,
    required this.inset,
    required this.onProfile,
    this.onBack,
    this.split = false,
    this.memberName,
    this.badgeName,
    this.memberMedal,
  });

  final Widget avatar;
  final double inset;
  final bool split;
  final String? memberName;
  final String? badgeName;
  final Widget? memberMedal;
  final VoidCallback onProfile;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final typography = tokens.vip.typography;
    final strings = FFLocalizations.of(context);
    final spacing = tokens.spacing;
    final name = memberName?.trim();
    final accountTitle = strings.getText('gfj3b9xn');

    Widget command(
            String key, String tooltip, IconData icon, VoidCallback tap) =>
        IconButton(
          key: ValueKey(key),
          tooltip: tooltip,
          onPressed: tap,
          style: IconButton.styleFrom(
            minimumSize: const Size.square(kMinInteractiveDimension),
            foregroundColor: tokens.home.historyAccent,
          ),
          icon: Icon(icon, size: 19),
        );

    final upright = split && name != null;
    return Stack(children: [
      Positioned.fill(child: IgnorePointer(child: _MemberSilk(split: split))),
      Padding(
        padding: EdgeInsets.fromLTRB(
            inset, upright ? spacing.xl : spacing.sm, inset, spacing.sm),
        child: LayoutBuilder(builder: (context, bounds) {
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          final width = bounds.maxWidth;
          final portraitSize = upright
              ? 118.0
              : width < 340
                  ? 48.0
                  : 52.0;
          final medalSize =
              upright ? 60.0 : (width * .14).clamp(48.0, 72.0).toDouble();
          final hasName = name != null && name.isNotEmpty;
          final artwork = name == null
              ? SizedBox.square(
                  dimension: medalSize,
                  child: HomeRaisedArtwork(
                      asset: 'assets/images/home/vip_amethyst_medal.webp',
                      imageKey: const ValueKey('vip-page-medal'),
                      width: medalSize,
                      fallback: Icons.workspace_premium_rounded,
                      foreground: tokens.vip.goldLight))
              : memberMedal;
          final medal = artwork == null
              ? null
              : ConstrainedBox(
                  constraints:
                      BoxConstraints(maxWidth: medalSize, maxHeight: medalSize),
                  child: artwork,
                );
          final back = strings.getVariableText(
              frText: 'Retour', enText: 'Back', crText: 'Retounen');
          final portrait = Tooltip(
            message: strings.getText('ey6ffs78'),
            child: DecoratedBox(
              decoration: BoxDecoration(
                  shape: BoxShape.circle, gradient: tokens.vip.medallion),
              child: Padding(
                padding: EdgeInsets.all(upright ? 2 : 1.5),
                child: Material(
                  shape: CircleBorder(
                      side: BorderSide(
                          width: 2, color: tokens.vip.illustrationInk)),
                  color: tokens.vip.canopy,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const ValueKey('vip-profile-button'),
                    onTap: onProfile,
                    customBorder: const CircleBorder(),
                    child: Ink(
                      width: portraitSize,
                      height: portraitSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: tokens.vip.felt,
                      ),
                      padding: const EdgeInsets.all(2),
                      child: ExcludeSemantics(child: ClipOval(child: avatar)),
                    ),
                  ),
                ),
              ),
            ),
          );
          final identity = Column(
            crossAxisAlignment:
                upright ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text(
                  hasName ? name : badgeName ?? accountTitle,
                  textAlign: upright ? TextAlign.center : TextAlign.start,
                  style: typography
                      .heading(upright
                          ? 32
                          : width >= 340
                              ? 27
                              : 24)
                      .copyWith(color: theme.primaryText),
                ),
              ),
              if (hasName && badgeName != null) ...[
                SizedBox(height: spacing.xs),
                Text(badgeName!,
                    textAlign: upright ? TextAlign.center : TextAlign.start,
                    style: typography.supporting.copyWith(
                        color: tokens.vip.goldLight, letterSpacing: .35)),
              ],
            ],
          );
          final seal = medal == null || (name != null && badgeName == null)
              ? medal
              : CustomPaint(
                  key: const ValueKey('vip-medal-frame'),
                  painter: _MedalEngraving(
                    base: tokens.vip.illustrationInk,
                    foil: tokens.vip.champagne,
                    lavender: tokens.home.amethystGlow,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(spacing.sm),
                    child: medal,
                  ),
                );
          final identityBelow = name != null && width / scale < 260;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                upright ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
              if (upright) ...[
                SizedBox(width: double.infinity, height: spacing.xl),
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CustomPaint(
                      painter: _PortraitHalo(
                          tokens.vip.champagne, tokens.home.amethystGlow),
                      child: Padding(
                        padding: EdgeInsets.all(spacing.xl),
                        child: portrait,
                      ),
                    ),
                    if (seal != null) seal,
                  ],
                ),
                SizedBox(height: spacing.md),
                identity,
                SizedBox(height: spacing.xl),
              ] else ...[
                Row(
                  children: [
                    if (name != null) ...[
                      portrait,
                      SizedBox(width: width < 340 ? spacing.sm : spacing.md),
                    ],
                    if (identityBelow)
                      const Spacer()
                    else
                      Expanded(child: identity),
                    if (seal != null) ...[SizedBox(width: spacing.sm), seal],
                  ],
                ),
                if (identityBelow) ...[
                  SizedBox(height: spacing.sm),
                  identity,
                ],
              ],
              if (onBack != null || name == null) ...[
                SizedBox(height: spacing.sm),
                Wrap(spacing: spacing.xs, children: [
                  if (onBack != null)
                    command('vip-back-button', back, Icons.arrow_back_rounded,
                        onBack!),
                  if (name == null)
                    command('vip-profile-button', strings.getText('ey6ffs78'),
                        Icons.person_outline_rounded, onProfile),
                ]),
              ],
            ],
          );
        }),
      )
    ]);
  }
}

// Dissolve the silk into the page at the sides of the desktop column and
// below the profile. It never covers the name or intercepts a gesture.
class _MemberSilk extends StatelessWidget {
  const _MemberSilk({required this.split});
  final bool split;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final vip = theme.designToken.vip;
    final ink = vip.canopy;
    final clear = ink.withValues(alpha: 0);
    final silk = ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [clear, ink, ink, clear],
          stops: const [0, .35, .84, 1]).createShader(bounds),
      child: Image.asset(FFVipMaterials.silkAsset,
          fit: BoxFit.cover,
          alignment: split ? const Alignment(.18, 1) : const Alignment(0, .90),
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) => const SizedBox.shrink()),
    );
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        colors: [clear, ink, ink, clear],
        stops: split ? const [0, .18, .82, 1] : const [0, .04, .96, 1],
      ).createShader(bounds),
      child: CustomPaint(
        painter: EclatPainter(theme, EclatSurface.amethyst),
        child: DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [ink, ink.withValues(alpha: .58), clear])),
            child: silk),
      ),
    );
  }
}

// The large desktop portrait echoes the radial engraving on the badge.
class _PortraitHalo extends CustomPainter {
  const _PortraitHalo(this.foil, this.light);
  final Color foil;
  final Color light;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final pen = Paint()
      ..shader = RadialGradient(
          colors: [light.withValues(alpha: .34), light.withValues(alpha: 0)],
          stops: const [.52, 1]).createShader(Offset.zero & size);
    canvas.drawCircle(center, radius, pen);
    pen
      ..shader = null
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6
      ..color = foil.withValues(alpha: .4);
    canvas.drawCircle(center, radius * .70, pen);
    final rays = Path();
    for (var i = 0; i < 96; i++) {
      final angle = 2 * math.pi * i / 96;
      final start = center + Offset.fromDirection(angle, radius * .75);
      final end = center +
          Offset.fromDirection(
              angle,
              radius *
                  (i % 8 == 0
                      ? .94
                      : i % 2 == 0
                          ? .85
                          : .79));
      rays.moveTo(start.dx, start.dy);
      rays.lineTo(end.dx, end.dy);
    }
    canvas.drawPath(rays, pen);
  }

  @override
  bool shouldRepaint(_PortraitHalo old) =>
      foil != old.foil || light != old.light;
}

class _MedalEngraving extends CustomPainter {
  const _MedalEngraving(
      {required this.foil, required this.lavender, required this.base});

  final Color base;

  final Color foil;
  final Color lavender;

  static const _petals = 6;
  static const _strands = 4;
  static final _rosette = _engravedPath();
  static Path _engravedPath() {
    final path = Path();
    for (var i = 0; i < 360; i++) {
      final angle = 2 * math.pi * i / 360;
      final r = .87 + .13 * math.cos(_petals * angle);
      final x = r * math.cos(angle);
      final y = r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide / 2 - 1) / 1.08;
    final pen = Paint()..style = PaintingStyle.stroke;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(radius);
    canvas.drawCircle(
        Offset.zero, .98, Paint()..color = Color.lerp(base, lavender, .12)!);
    pen.strokeWidth = .85 / radius;
    pen.color = foil.withValues(alpha: .74);
    for (var i = 0; i < _strands; i++) {
      canvas.drawPath(_rosette, pen);
      canvas.rotate(2 * math.pi / (_petals * _strands));
    }
    pen.strokeWidth = .65 / radius;
    pen.color = foil.withValues(alpha: .58);
    canvas.drawCircle(Offset.zero, 1.035, pen);
    canvas.drawCircle(Offset.zero, 1.08, pen);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MedalEngraving old) =>
      foil != old.foil || lavender != old.lavender || base != old.base;
}

class VipHeaderAvatar extends StatelessWidget {
  const VipHeaderAvatar(
      {super.key, required this.name, required this.photoUrl});

  final String name;
  final String photoUrl;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final words = name.trim().split(RegExp(r'\s+'));
    final initials = name.trim().isEmpty
        ? ''
        : (words.first.characters.first +
                (words.length > 1 ? words.last.characters.first : ''))
            .toUpperCase();
    final fallback = initials.isEmpty
        ? Icon(Icons.person_outline_rounded, color: theme.primaryText)
        : LayoutBuilder(
            builder: (context, bounds) => Center(
                    child: Padding(
                  padding: EdgeInsets.all(theme.designToken.spacing.xs),
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(initials,
                          style: theme.designToken.vip.typography
                              .heading(bounds.maxWidth >= 96 ? 42 : 22)
                              .copyWith(color: theme.onDecorative))),
                )));
    if (photoUrl.isEmpty) return fallback;
    return CachedNetworkImage(
      key: ValueKey(photoUrl),
      imageUrl: photoUrl,
      fit: BoxFit.cover,
      placeholder: (_, __) => fallback,
      errorWidget: (_, __, ___) => fallback,
    );
  }
}
