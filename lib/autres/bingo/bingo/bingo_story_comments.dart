import 'dart:math' as math;

import 'package:flutter/material.dart';
import '/components/public_username_builder.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import 'bingo_comment_service.dart';
import 'bingo_public_comments_sheet.dart';

/// Public excerpts share one tap target. Only the layers inside move, keeping
/// the ticket and controls still even when a long comment comes to the front.
class BingoStoryComments extends StatelessWidget {
  const BingoStoryComments({
    super.key,
    required this.comments,
    required this.count,
    required this.progress,
    required this.onTap,
    required this.viewerId,
  });

  final List<BingoPublicComment> comments;
  final int? count;
  final Animation<double>? progress;
  final VoidCallback? onTap;
  final String viewerId;

  @override
  Widget build(BuildContext context) {
    if (comments.isEmpty) return const SizedBox.shrink();
    final theme = FlutterFlowTheme.of(context);
    final t = theme.designToken;
    final sp = t.spacing;
    final scaler = MediaQuery.textScalerOf(context);
    final compact = MediaQuery.sizeOf(context).height < 670;
    final step = math.max(compact ? sp.lg + sp.xs : sp.xl,
        scaler.scale(theme.bodySmall.fontSize!) * 1.2 + sp.sm);
    final frontHeight = math.max(kMinInteractiveDimension,
        scaler.scale(theme.bodyMedium.fontSize!) * 2.4 + sp.sm);
    final size = math.min(comments.length, bingoCommentPreviewLimit);
    // Leave two readable layers on short phones with enlarged text. All
    // three messages still take turns in the foreground.
    final layers = compact && frontHeight > kMinInteractiveDimension
        ? math.min(size, 2)
        : size;
    final radius = BorderRadiusDirectional.only(
      topStart: Radius.circular(t.radius.lg),
      topEnd: Radius.circular(t.radius.lg),
      bottomEnd: Radius.circular(t.radius.lg),
      bottomStart: Radius.circular(t.radius.sm),
    );

    Widget bubble(int index, double depth) => _CommentBubble(
          comment: comments[index % size],
          owned: comments[index % size].isOwnedBy(viewerId),
          count: count,
          single: size == 1,
          depth: depth,
          radius: radius,
          step: step,
          frontHeight: frontHeight,
        );

    Widget deck(int first, double move) {
      // The front card slips away, then reappears behind the stack.
      // The other messages stay visible throughout the change of order.
      Widget layer(int slot) {
        final recycling = slot == 0 && move > 0;
        final behind = recycling && move >= .5;
        final depth = behind ? layers - 1.0 : math.max(0.0, slot - move);
        final inset = depth * sp.md;
        Widget card = bubble(first + (behind ? layers : slot), depth);
        if (recycling) {
          final opacity = (move * 2 - 1).abs();
          card = Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(0, (behind ? -1 : 1) * sp.sm * (1 - opacity)),
              child: card,
            ),
          );
        }
        return Positioned(
          top: (layers - 1 - depth) * step,
          left: inset,
          right: inset,
          child: card,
        );
      }

      return SizedBox(
        height: frontHeight + (layers - 1) * step,
        child: Stack(clipBehavior: Clip.none, children: [
          if (move >= .5) layer(0),
          for (int slot = layers - 1; slot > 0; slot--) layer(slot),
          if (move < .5) layer(0),
        ]),
      );
    }

    final clock = progress;
    final resting = <int, Widget>{};
    Widget still(int first) => resting.putIfAbsent(
        first, () => size == 1 ? bubble(0, 0) : deck(first, 0));
    final animate = clock != null &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context) &&
        TickerMode.valuesOf(context).enabled;

    // Five reading intervals in the 15 s story. Reusing its clock freezes
    // even a half-finished transition on hold, share or opening the sheet.
    final content = !animate
        ? still(0)
        : AnimatedBuilder(
            animation: clock,
            builder: (_, __) {
              final elapsed = clock.value * 5;
              if (elapsed < .15) {
                final show = Curves.easeOutCubic.transform(elapsed / .15);
                return Opacity(
                    opacity: show,
                    child: Transform.translate(
                      offset: Offset(0, sp.sm * (1 - show)),
                      child: still(0),
                    ));
              }
              if (size == 1) return still(0);
              final turn = math.min(4, elapsed.floor());
              final first = turn % size;
              final phase = elapsed - turn;
              if (turn == 4 || phase <= .84) return still(first);
              return deck(
                  first,
                  Curves.easeInOutCubic
                      .transform(((phase - .84) / .16).clamp(0.0, 1.0)));
            },
          );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 336),
        child: MergeSemantics(
          child: Semantics(
            button: onTap != null,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: const ValueKey('bingo-story-comments-preview-open'),
                onTap: onTap,
                customBorder: RoundedRectangleBorder(borderRadius: radius),
                child: RepaintBoundary(child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CommentBubble extends StatelessWidget {
  const _CommentBubble({
    required this.comment,
    required this.owned,
    required this.count,
    required this.single,
    required this.depth,
    required this.radius,
    required this.step,
    required this.frontHeight,
  });

  final BingoPublicComment comment;
  final bool owned;
  final int? count;
  final bool single;
  final double depth;
  final BorderRadiusDirectional radius;
  final double step;
  final double frontHeight;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final t = theme.designToken;
    final sp = t.spacing;
    final home = t.home;
    final strings = FFLocalizations.of(context);
    final focus = 1 - depth.clamp(0.0, 1.0);
    final front = focus >= .5;
    final style = front ? theme.bodyMedium : theme.bodySmall;
    final total = count;
    final backHeight = step + sp.sm;
    final avatarRadius = 10 + 5 * focus;
    return Container(
      key: front ? const ValueKey('bingo-story-comment-preview') : null,
      height: backHeight + (frontHeight - backHeight) * focus,
      padding: EdgeInsetsDirectional.only(
        start: sp.sm,
        end: sp.md,
        bottom: sp.sm * (1 - focus),
      ),
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(colors: [
          Color.lerp(home.purplePrism.first, home.surface.colors.first, .5)!
              .withValues(alpha: .94 - depth * .09),
          home.hero.colors[1].withValues(alpha: .97 - depth * .08),
          home.bluePrism.first.withValues(alpha: .93 - depth * .08),
        ]),
        border: Border.all(
            color: theme.primaryText.withValues(alpha: .30 - .06 * depth)),
      ),
      child: Row(
        mainAxisSize: single ? MainAxisSize.min : MainAxisSize.max,
        children: [
          // CircleAvatar implicitly animates its radius. Keep its footprint
          // tied to the story clock, even when paused mid-transition.
          SizedBox.square(
            key: ValueKey(comment.id),
            dimension: avatarRadius * 2,
            child: BingoCommentAvatar(
              key: front
                  ? const ValueKey('bingo-story-comment-preview-avatar')
                  : null,
              comment: comment,
              radius: avatarRadius,
            ),
          ),
          SizedBox(width: sp.sm + sp.xs * focus),
          Flexible(
            fit: single ? FlexFit.loose : FlexFit.tight,
            child: PublicUsernameBuilder(
              author: comment.publicUsername,
              builder: (name) => Text.rich(
                TextSpan(children: [
                  if (name != null || owned)
                    TextSpan(
                      text: "${name ?? strings.getText('bingo_comment_you')}  ",
                      style: style.copyWith(
                        fontWeight: FontWeight.w800,
                        color: t.vip.goldLight,
                      ),
                    ),
                  TextSpan(text: comment.text),
                ]),
                key: front
                    ? const ValueKey('bingo-story-comment-preview-text')
                    : null,
                maxLines: front ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: style.copyWith(
                  height: 1.18,
                  color: theme.primaryText.withValues(alpha: 1 - depth * .09),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (front && total != null && total > 0) ...[
            SizedBox(width: sp.sm),
            Container(
                height: 18,
                width: 1,
                color: theme.primaryText.withValues(alpha: .2)),
            SizedBox(width: sp.sm),
            Icon(Icons.forum_outlined, color: home.bluePrism.last, size: 17),
            SizedBox(width: sp.xs),
            Text(
              '$total',
              semanticsLabel:
                  "${strings.getText('bingo_comments_view_all')} · $total",
              style: theme.labelMedium.copyWith(
                color: theme.primaryText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
