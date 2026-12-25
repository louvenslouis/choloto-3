import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '/backend/schema/prediction_record.dart';
import '/backend/schema/structs/predictions_struct.dart';
import '/components/jewel_poster.dart';
import '/components/vip_motion.dart';
import '/components/vip_audio_bar.dart';
import '/vip/vip_audio.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/internationalization.dart' show kTranslationsMap;

enum _Category {
  favorite('viphstfav', 'favorite', Icons.star_outline_rounded,
      FFVipJewel.tourmaline),
  soutni('viphstsou', 'soutni', Icons.volunteer_activism_rounded,
      FFVipJewel.aquamarine),
  boloto('viphstbol', 'boloto', Icons.casino_outlined, FFVipJewel.sapphire),
  mariage('viphstmar', 'mariage', Icons.link_rounded, FFVipJewel.ruby),
  threeDigits(
      'viphstc3f', 'three_digits', Icons.looks_3_outlined, FFVipJewel.amethyst),
  fourDigits(
      'viphstc4f', 'four_digits', Icons.looks_4_outlined, FFVipJewel.emerald),
  extra('viphstext', 'extra', Icons.auto_awesome_outlined, FFVipJewel.amber);

  const _Category(this.labelKey, this.artwork, this.icon, this.jewel);
  final String labelKey;
  final String artwork;
  final IconData icon;
  final FFVipJewel jewel;

  bool get hasPairs => this == mariage || this == extra;

  // From the right and bottom edges of the 4:3 WebPs to the leftmost
  // and highest points of each object. The rest is unprinted velvet.
  Offset get subject => switch (this) {
        favorite => const Offset(.56, .80),
        soutni => const Offset(.52, .86),
        boloto => const Offset(.51, .84),
        mariage => const Offset(.54, .81),
        threeDigits => const Offset(.56, .88),
        fourDigits => const Offset(.51, .83),
        extra => const Offset(.53, .86),
      };
}

const _artAspectRatio = 4 / 3;
final _numberPair = RegExp(r'^([0-9]+)(\s*[*xX×]\s*)([0-9]+)$');
final _twoDigits = RegExp(r'^\d{2}$');
final _doubleTriple = RegExp(r'^\d{3}-\d{3}$');

List<(int, String)> _publishedValues(_Category category, List<String> slots) {
  final result = <(int, String)>[];
  for (var i = 0; i < slots.length; i++) {
    final start = i;
    var value = slots[i].trim();
    if (value.isEmpty) continue;
    if (category.hasPairs && !_numberPair.hasMatch(value)) {
      // The dashboard editor can split one pair at either or both spaces.
      var candidate = value;
      for (var next = start + 1;
          next < slots.length && next <= start + 2;
          next++) {
        final part = slots[next].trim();
        if (part.isEmpty) break;
        candidate = '$candidate $part';
        if (_numberPair.hasMatch(candidate)) {
          value = candidate;
          i = next;
          break;
        }
      }
    }
    result.add((start, value));
  }
  return result;
}

class VipPredictionPanel extends StatelessWidget {
  const VipPredictionPanel({super.key, required this.prediction, this.expires});
  final DateTime? expires;

  final PredictionRecord prediction;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        // Track widths are measured during build, including before Inter loads.
        listenable: PaintingBinding.instance.systemFonts,
        builder: (context, _) => withVipAudio(
            prediction, (audio) => _buildPanel(context, audio),
            expires: expires),
      );

  Widget _buildPanel(BuildContext context, VipAudioController? audio) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final spacing = tokens.spacing;
    final type = tokens.vip.typography;
    final strings = FFLocalizations.of(context);
    final groups = [
      (prediction.favori, _Category.favorite),
      (prediction.soutni, _Category.soutni),
      (prediction.boloto, _Category.boloto),
      (prediction.mariage, _Category.mariage),
      (prediction.chif3, _Category.threeDigits),
      (prediction.chif4, _Category.fourDigits),
      (prediction.extra, _Category.extra),
    ];
    final date = dateTimeFormat('MMMMEEEEd', prediction.date,
        locale: strings.languageCode);
    final (period, icon) = switch (prediction.periode.trim().toLowerCase()) {
      'midi' || 'midday' => (
          strings.getText('home_draw_midday'),
          Icons.wb_sunny_rounded
        ),
      'soir' || 'evening' || 'aswè' => (
          strings.getText('home_draw_evening'),
          Icons.nightlight_round
        ),
      _ => (prediction.periode.trim(), null),
    };
    return LayoutBuilder(builder: (context, constraints) {
      final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final available = constraints.maxWidth / textScale;
      final compact = available < 440;
      final gap = compact ? spacing.sm + spacing.xs : spacing.md;
      final wideBoard = available >= 640;
      final singleColumn = available < 280;
      final cardSpace =
          singleColumn ? available : (available - gap / textScale) / 2;
      final titleStyle =
          type.predictionTitle(compact: !wideBoard, narrow: cardSpace < 156);
      final rows = singleColumn
          ? [
              for (final group in groups) [group]
            ]
          : [
              groups.sublist(0, 2),
              groups.sublist(2, 4),
              if (wideBoard)
                groups.sublist(4)
              else ...[groups.sublist(4, 6), groups.sublist(6)],
            ];
      final hasPercent = prediction.hasPourcentage();
      final inline = available >= 280;
      final periodLabel = Text(period,
          style: type.supporting.copyWith(color: tokens.vip.goldLight));
      final label = Text(strings.getText('vipproblb'),
          style: type.supporting.copyWith(color: tokens.home.mutedText));
      final details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              date.isEmpty
                  ? strings.getText('viphstnod')
                  : date[0].toUpperCase() + date.substring(1),
              style: type.heading(compact ? 20 : 26),
            ),
          ),
          if (period.isNotEmpty || (hasPercent && inline)) ...[
            SizedBox(height: spacing.xs),
            Row(children: [
              if (icon != null) ...[
                Icon(icon, color: tokens.vip.champagne, size: spacing.md),
                SizedBox(width: spacing.xs),
              ],
              if (period.isNotEmpty)
                if (icon == null) Flexible(child: periodLabel) else periodLabel,
              if (hasPercent && inline) ...[
                Expanded(
                    child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: spacing.sm),
                  child: Divider(
                      color: tokens.vip.plaqueEdge, height: 1, thickness: .6),
                )),
                label,
              ],
            ]),
          ],
        ],
      );
      final dial = _ProbabilityDial(percent: prediction.pourcentage);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: details),
            if (hasPercent && inline) ...[
              SizedBox(width: spacing.sm),
              dial,
            ],
          ]),
          if (hasPercent && !inline) ...[
            SizedBox(height: spacing.sm),
            MergeSemantics(
                child: Row(children: [
              Expanded(child: label),
              SizedBox(width: spacing.sm),
              dial
            ])),
          ],
          SizedBox(height: gap),
          if (audio != null) ...[VipAudioBar(audio), SizedBox(height: gap)],
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) SizedBox(height: gap),
            _predictionRow(
              row,
              audio: audio,
              width: constraints.maxWidth,
              gap: gap,
              titleStyle: titleStyle,
            ).vipEntrance(delayMs: 50 + index * 45),
          ],
        ],
      );
    });
  }

  Widget _predictionRow(
    List<(PredictionsStruct, _Category)> row, {
    required VipAudioController? audio,
    required double width,
    required double gap,
    required TextStyle titleStyle,
  }) {
    final cardWidth = (width - gap * (row.length - 1)) / row.length;
    final extraBand = row.length == 1 && row.first.$2 == _Category.extra;
    // Wide tiles read horizontally. The content can always grow past this
    // baseline, including a single published selection at large text sizes.
    final minimumHeight = extraBand
        ? (cardWidth * .22).clamp(72.0, 104.0).toDouble()
        : min(
            cardWidth / _artAspectRatio * (cardWidth < 195 ? .80 : .94), 192.0);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (column, entry) in row.indexed) ...[
            if (column > 0) SizedBox(width: gap),
            vipAudioHighlight(
                audio,
                switch (entry.$2) {
                  _Category.favorite => 'favori',
                  _Category.threeDigits => 'chif3',
                  _Category.fourDigits => 'chif4',
                  _ => entry.$2.name,
                },
                _PredictionCard(
                  key: ValueKey('vip-prediction-${entry.$2.name}'),
                  group: entry.$1,
                  band: extraBand,
                  category: entry.$2,
                  width: cardWidth,
                  minimumHeight: minimumHeight,
                  titleStyle: titleStyle,
                ),
                icon: cardWidth >= 165 &&
                    entry.$1.boul.where((v) => v.trim().isNotEmpty).length <=
                        2 &&
                    (entry.$2 == _Category.favorite ||
                        entry.$2 == _Category.soutni)),
          ],
        ],
      ),
    );
  }
}

// Use only the published percentage. Keep unusual legacy values legible
// without drawing a misleading arc.
class _ProbabilityDial extends StatelessWidget {
  const _ProbabilityDial({required this.percent});
  final int percent;

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    final vip = tokens.vip;
    final size = percent == 100 ? 17.0 : 20.0;
    final label = Text('$percent%',
        style: vip.typography.numeral(size).copyWith(color: vip.goldLight));
    if (percent < 0 || percent > 100) return label;
    final scale = MediaQuery.textScalerOf(context).scale(size) / size;
    return SizedBox.square(
      dimension: 56 * scale,
      child: Stack(alignment: Alignment.center, children: [
        Positioned.fill(
            child: ExcludeSemantics(
                child: ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: vip.medallion.createShader,
                    child: CircularProgressIndicator(
                      key: const ValueKey('vip-percentage-ring'),
                      value: percent / 100,
                      strokeWidth: 2.25,
                      strokeCap: StrokeCap.round,
                      padding: EdgeInsets.all(tokens.spacing.xs / 2),
                      color: vip.champagne,
                      backgroundColor: vip.badgeEdge,
                    )))),
        label,
      ]),
    );
  }
}

// The picture is sized last. Its subject can sit next to the actual text or
// below a long selection without forcing its neighbour onto a different grid.
class _PosterLayout extends MultiChildRenderObjectWidget {
  _PosterLayout({
    required this.inset,
    required this.gap,
    required this.minimumHeight,
    required this.subject,
    required this.band,
    required Widget artwork,
    required Widget numbers,
    required Widget caption,
  }) : super(children: [artwork, numbers, caption]);

  final double inset;
  final double gap;
  final double minimumHeight;
  final Offset subject;
  final bool band;

  @override
  _RenderPoster createRenderObject(BuildContext context) => _RenderPoster((
        inset: inset,
        gap: gap,
        minimumHeight: minimumHeight,
        subject: subject,
        band: band
      ));

  @override
  void updateRenderObject(BuildContext context, _RenderPoster renderObject) {
    renderObject.metrics = (
      inset: inset,
      gap: gap,
      minimumHeight: minimumHeight,
      subject: subject,
      band: band
    );
  }
}

typedef _PosterMetrics = ({
  double inset,
  double gap,
  double minimumHeight,
  Offset subject,
  bool band
});

class _PosterParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderPoster extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PosterParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PosterParentData> {
  _RenderPoster(this._metrics);

  _PosterMetrics _metrics;
  set metrics(_PosterMetrics value) {
    if (_metrics == value) return;
    _metrics = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PosterParentData) {
      child.parentData = _PosterParentData();
    }
  }

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeDryLayout(BoxConstraints.tightFor(width: width)).height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, dry: true);

  @override
  void performLayout() => size = _layout(constraints, dry: false);

  Size _layout(BoxConstraints bounds, {required bool dry}) {
    final (:inset, :gap, :minimumHeight, :subject, :band) = _metrics;
    final width = bounds.maxWidth;
    final art = firstChild!;
    final figures = childAfter(art)!;
    final caption = lastChild!;
    Size measure(RenderBox child, double padding) {
      final limit = BoxConstraints(maxWidth: max(0, width - padding));
      if (dry) return child.getDryLayout(limit);
      child.layout(limit, parentUsesSize: true);
      return child.size;
    }

    final text = measure(figures, 2 * inset);
    // Even a translated or custom title keeps the bottom right free.
    final title = measure(caption, inset + width * .29);
    // The wide Extra row can read like a single ticket. A long custom
    // caption or enlarged digits fall back to the vertical arrangement.
    final fromLeft = inset + title.width + gap * 2;
    final across = band && fromLeft + text.width + gap <= width * .80;
    final side = (width - (across ? fromLeft : inset) - text.width - gap * .5) /
        subject.dx;
    final besideTitle =
        max(0.0, width - inset - title.width - gap * .5) / subject.dx;
    final minArt = min(besideTitle, min(width * .51, 132.0));
    final afterText = max(title.height + gap * 1.8,
        side < minArt ? minArt * subject.dy / _artAspectRatio + gap * .5 : 0.0);
    final padding = max(gap, min(inset, minimumHeight * .08));
    final height = bounds.constrainHeight(max(
        minimumHeight,
        across
            ? max(text.height, title.height) + gap * 2
            : padding + text.height + afterText));
    if (!dry) {
      final spare = height - text.height - afterText - padding;
      // Keep adjacent rows on the same baseline. Centre the selection only
      // when the entire still life fits beside it on a landscape card.
      final top = across
          ? (height - text.height) / 2
          : padding + (width > height * 1.8 ? max(0.0, spare) * .5 : 0);
      final below = (height - top - text.height - gap * .5) *
          _artAspectRatio /
          subject.dy;
      final artWidth = min(
          min(besideTitle, min(width, height * _artAspectRatio)),
          max(side, below));
      final artHeight = artWidth / _artAspectRatio;
      final imageSize = Size(artWidth, artHeight);
      final layer = _PredictionArtwork.margin.inflateSize(imageSize);
      art.layout(BoxConstraints.tight(layer));
      void place(RenderBox child, double x, double y) {
        (child.parentData! as BoxParentData).offset = Offset(x, y);
      }

      place(art, width - layer.width, height - layer.height);
      place(
          figures,
          across
              ? (fromLeft + width - artWidth * subject.dx - gap - text.width) /
                  2
              : inset,
          top);
      place(caption, inset,
          across ? (height - title.height) / 2 : height - title.height - gap);
    }
    return Size(width, height);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _PredictionCard extends StatelessWidget {
  const _PredictionCard({
    super.key,
    required this.group,
    required this.band,
    required this.category,
    required this.width,
    required this.minimumHeight,
    required this.titleStyle,
  });

  final PredictionsStruct group;
  final bool band;
  final _Category category;
  final double width;
  final double minimumHeight;
  final TextStyle titleStyle;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final spacing = tokens.spacing;
    final type = tokens.vip.typography;
    final strings = FFLocalizations.of(context);
    final name = group.name.trim();
    final knownNames = kTranslationsMap[category.labelKey]!.values;
    final label = name.isEmpty || knownNames.contains(name.toUpperCase())
        ? strings.getText(category.labelKey)
        : name;
    final values = _publishedValues(category, group.boul);
    final textScaler = MediaQuery.textScalerOf(context);
    final logicalWidth = width * 16 / textScaler.scale(16);
    final small = logicalWidth < 200;
    final inset = logicalWidth < 156
        ? spacing.sm
        : small
            ? spacing.sm + spacing.xs
            : spacing.md;
    final contentWidth = width - 2 * inset;
    final multipleSize =
        _seriesSize(context, values, logicalWidth, contentWidth);
    final numbers = <_PredictionValue>[];
    for (final (index, value) in values) {
      final pair = category.hasPairs ? _numberPair.firstMatch(value) : null;
      final length =
          pair == null ? value.length : pair[1]!.length + 1 + pair[3]!.length;
      final size = switch (length) {
        > 7 => small ? 25.0 : 34.0,
        _ when category == _Category.extra && values.length == 1 =>
          (logicalWidth * (band ? .13 : .15)).clamp(28.0, 52.0).toDouble(),
        <= 3 when values.length == 1 => small ? 46.0 : 60.0,
        _ => multipleSize,
      };
      numbers.add(_PredictionValue(
        value: value,
        style: type.posterNumber(size),
        pair: pair,
        market: switch ((category, index)) {
          (_Category.favorite, 0 || 1) ||
          (_Category.soutni, 1) =>
            strings.getText('xm4yj0vd'),
          (_Category.soutni, 0) => strings.getText('vip_market_gg_ny'),
          _ => null,
        },
      ));
    }
    final marketCount =
        numbers.takeWhile((entry) => entry.market != null).length;
    final Widget selection;
    if (numbers.isEmpty) {
      selection = Text('—',
          semanticsLabel: strings.getText('viphstnos'),
          style: type.numeral(small ? 32 : 40));
    } else if (category == _Category.mariage ||
        numbers.any((n) => n.pair != null)) {
      selection =
          _PairValues(category: category, values: numbers, width: contentWidth);
    } else if (marketCount > 0) {
      selection = _MarketValues(
        values: numbers,
        marketCount: marketCount,
        width: contentWidth,
      );
    } else {
      selection = _NumberGrid(
          values: numbers,
          width: contentWidth,
          stackPairs: category == _Category.fourDigits ||
              category == _Category.threeDigits,
          trio: category == _Category.boloto);
    }

    return SizedBox(
      width: width,
      child: JewelPredictionFrame(
        jewel: category.jewel,
        child: MergeSemantics(
          child: Semantics(
            label: label,
            child: _PosterLayout(
              minimumHeight: minimumHeight,
              inset: inset,
              gap: max(spacing.sm, textScaler.scale(spacing.sm)),
              subject: category.subject,
              band: band && values.length == 1 && logicalWidth >= 280,
              artwork: _PredictionArtwork(category: category),
              numbers: selection,
              caption: ExcludeSemantics(
                child: JewelPosterCaption(
                  child: Text(label, style: titleStyle),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Use a common type size on each card. Measure the exact strings that have
  // to stay together, then allow the grid to reflow at large accessibility sizes.
  double _seriesSize(BuildContext context, List<(int, String)> values,
      double logicalWidth, double contentWidth) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    final type = tokens.vip.typography;
    final gap = tokens.spacing.sm + tokens.spacing.xs;
    final initial = (logicalWidth / 5.4)
        .roundToDouble()
        .clamp(27.0, logicalWidth >= 300 ? 52.0 : 44.0)
        .toDouble();
    final trio = category == _Category.boloto &&
        values.length == 3 &&
        values.every((v) => _twoDigits.hasMatch(v.$2));
    final triples = category == _Category.threeDigits &&
        values.any((v) => _doubleTriple.hasMatch(v.$2));
    final fourDigitGrid = category == _Category.fourDigits && values.length > 2;
    if (!trio && !triples && !fourDigitGrid) return initial;
    final widths = _ValueMeasure(context);
    try {
      if (fourDigitGrid) {
        if (logicalWidth >= 200) return 40;
        final limit = (contentWidth - gap) / 2;
        return widths.of('0000', type.posterNumber(32)) > limit &&
                widths.of('0000', type.posterNumber(28)) <= limit
            ? 28
            : 32;
      }
      final limit = trio ? (contentWidth - 2 * gap) / 3 : contentWidth;
      final style = type.posterNumber(initial);
      final longest = values.map((v) => widths.of(v.$2, style)).reduce(max);
      if (longest <= limit) return initial;
      // Below this size a second line is preferable to smaller digits.
      return max(24, (initial * limit / longest).floorToDouble());
    } finally {
      widths.dispose();
    }
  }
}

class _PredictionArtwork extends StatelessWidget {
  const _PredictionArtwork({required this.category});
  final _Category category;

  // Keep the mask outside the image's exposed edges: CanvasKit can otherwise
  // leave a hairline where the layer ends on a fractional device pixel.
  static const margin = EdgeInsets.only(top: 2, left: 2);

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    final mask = category.jewel.light;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => RadialGradient(
          center: const Alignment(.49, .12),
          radius: .56,
          colors: [
            mask,
            mask.withValues(alpha: .62),
            mask.withValues(alpha: 0)
          ],
          stops: const [
            .53,
            .72,
            1
          ]).createShader(margin.deflateRect(rect)),
      child: Padding(
          padding: margin,
          child: Image.asset(
            'assets/images/vip_predictions/${category.artwork}.webp',
            key: ValueKey('vip-art-${category.name}'),
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: EdgeInsets.all(tokens.spacing.md),
                child: Icon(category.icon, color: tokens.home.amethystGlow),
              ),
            ),
          )),
    );
  }
}

class _PredictionValue extends StatelessWidget {
  const _PredictionValue({
    required this.value,
    required this.market,
    required this.pair,
    required this.style,
  });

  final String value;
  final String? market;
  final RegExpMatch? pair;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final type = FlutterFlowTheme.of(context).designToken.vip.typography;
    final match = pair;
    if (match == null) {
      if (_doubleTriple.hasMatch(value)) {
        return Text.rich(
            TextSpan(children: [
              TextSpan(text: value.substring(0, 3)),
              TextSpan(
                  text: '-',
                  style: type.pairSeparator(style).copyWith(
                      color: FlutterFlowTheme.of(context)
                          .designToken
                          .vip
                          .goldLight)),
              TextSpan(text: value.substring(4)),
            ]),
            style: style);
      }
      return Text(value, style: style);
    }
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: match[1]),
        TextSpan(text: match[2], style: type.pairSeparator(style)),
        TextSpan(text: match[3]),
      ]),
      style: style,
    );
  }
}

class _ValueMeasure {
  _ValueMeasure(BuildContext context)
      : _painter = TextPainter(
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        );

  final TextPainter _painter;

  double of(String text, TextStyle style) {
    _painter.text = TextSpan(text: text, style: style);
    _painter.layout();
    return _painter.width.ceilToDouble();
  }

  void dispose() => _painter.dispose();
}

class _MarketValues extends StatelessWidget {
  const _MarketValues({
    required this.values,
    required this.marketCount,
    required this.width,
  });

  final List<_PredictionValue> values;
  final int marketCount;
  final double width;

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    final marketStyle = tokens.vip.typography.market;
    final gap = tokens.spacing.sm;
    final widths = _ValueMeasure(context);
    final labelled = values.take(marketCount);
    final labelWidth = labelled
        .map((entry) => widths.of(entry.market!, marketStyle))
        .reduce(max);
    final numberWidth = width - labelWidth - gap;
    Widget line(double height) => SizedBox(
          width: min(width, labelWidth + gap + tokens.spacing.lg),
          child: Divider(
            height: height,
            thickness: .7,
            color: tokens.vip.champagne.withValues(alpha: .38),
          ),
        );
    final rows = [
      for (final (index, entry) in labelled.indexed) ...[
        if (index > 0) line(tokens.spacing.xs),
        if (widths.of(entry.value, entry.style) <= numberWidth)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                  width: labelWidth,
                  child: Text(entry.market!, style: marketStyle)),
              SizedBox(width: gap),
              Flexible(child: entry),
            ],
          )
        else
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(entry.market!, style: marketStyle), entry],
          ),
      ],
      if (marketCount < values.length) ...[
        line(gap),
        _NumberGrid(values: values.sublist(marketCount), width: width),
      ],
    ];
    widths.dispose();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows,
    );
  }
}

class _NumberGrid extends StatelessWidget {
  const _NumberGrid(
      {required this.values,
      required this.width,
      this.stackPairs = false,
      this.trio = false});

  final bool stackPairs;
  final bool trio;

  final List<_PredictionValue> values;
  final double width;

  @override
  Widget build(BuildContext context) {
    if (values.length == 1) return values.first;
    if (stackPairs && values.length == 2) {
      return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: FlutterFlowTheme.of(context).designToken.spacing.xs,
          children: values);
    }
    final tokens = FlutterFlowTheme.of(context).designToken;
    final spacing = tokens.spacing;
    final gap = spacing.sm + spacing.xs;
    final scaler = MediaQuery.textScalerOf(context);
    final widths = _ValueMeasure(context);
    final advances = [
      for (final entry in values) widths.of(entry.value, entry.style)
    ];
    widths.dispose();
    final twoColumnLimit = (width - gap) / 2;
    final track = advances.where((w) => w <= twoColumnLimit).fold(0.0, max);
    final threeAcross = values.length == 3 &&
        advances.every((w) => w <= twoColumnLimit) &&
        3 * track + 2 * gap <= width * (trio ? 1 : .78);
    final columns = threeAcross ? 3 : 2;
    final rows = <Widget>[];
    var i = 0;
    while (i < values.length) {
      // A long selection owns its line. Short selections on either side
      // retain their published order and the same column starts.
      if (advances[i] > twoColumnLimit) {
        rows.add(values[i++]);
        continue;
      }
      final start = i++;
      while (i < values.length &&
          i - start < columns &&
          advances[i] <= twoColumnLimit) {
        i++;
      }
      final em = scaler.scale(values[start].style.fontSize!);
      rows.add(Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var cell = start; cell < i; cell++) ...[
            if (cell > start)
              SizedBox(
                height: em * values[start].style.height!,
                child: VerticalDivider(
                  width: gap,
                  thickness: .7,
                  indent: em * .25,
                  endIndent: em * .25,
                  color: tokens.vip.champagne.withValues(alpha: .38),
                ),
              ),
            if (cell < i - 1)
              SizedBox(width: track, child: values[cell])
            else
              Flexible(child: values[cell]),
          ],
        ],
      ));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: spacing.xs,
      children: rows,
    );
  }
}

class _PairValues extends StatelessWidget {
  const _PairValues(
      {required this.category, required this.values, required this.width});

  final _Category category;
  final List<_PredictionValue> values;
  final double width;

  @override
  Widget build(BuildContext context) {
    final spacing = FlutterFlowTheme.of(context).designToken.spacing;
    final type = FlutterFlowTheme.of(context).designToken.vip.typography;
    final widths = _ValueMeasure(context);
    final gap = spacing.xs * MediaQuery.textScalerOf(context).scale(16) / 16;
    final pairs = [
      for (final entry in values)
        if (entry.pair case final pair?)
          (
            first: widths.of(pair[1]!, entry.style),
            sign: widths.of(
                pair[2]!.trim(), type.posterSign(entry.style, pair[2]!.trim())),
            second: widths.of(pair[3]!, entry.style),
          )
        else
          null,
    ];
    widths.dispose();
    // Oversized historical pairs wrap independently, keeping them out of the
    // column measurements for pairs that can read on a single line.
    final fitting = pairs.nonNulls
        .where((p) => p.first + p.sign + p.second + 2 * gap <= width);
    final firstWidth = fitting.fold(0.0, (w, p) => max(w, p.first));
    final signWidth = fitting.fold(0.0, (w, p) => max(w, p.sign));
    final rows = <Widget>[];
    for (final (i, entry) in values.indexed) {
      final pair = entry.pair;
      final measured = pairs[i];
      if (pair == null || measured == null) {
        rows.add(entry);
        continue;
      }
      final aligned = measured.first <= firstWidth &&
          measured.sign <= signWidth &&
          firstWidth + signWidth + 2 * gap + measured.second <= width;
      final sign = pair[2]!.trim();
      rows.add(Semantics(
        key: ValueKey(category == _Category.extra
            ? 'vip-extra-pair-$i'
            : 'vip-marriage-pair-$i'),
        label: entry.value,
        excludeSemantics: true,
        child: aligned
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                      width: firstWidth,
                      child: Text(pair[1]!,
                          style: entry.style, textAlign: TextAlign.end)),
                  SizedBox(width: gap),
                  SizedBox(
                      width: signWidth,
                      child: FractionalTranslation(
                          // The font draws an asterisk above the figure centre.
                          translation: Offset(0, sign == '*' ? .17 : 0),
                          child: Text(sign,
                              style: type.posterSign(entry.style, sign),
                              textAlign: TextAlign.center))),
                  SizedBox(width: gap),
                  Flexible(child: Text(pair[3]!, style: entry.style)),
                ],
              )
            : entry,
      ));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: spacing.xs,
      children: rows,
    );
  }
}
