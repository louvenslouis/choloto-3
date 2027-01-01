import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/internationalization.dart';
import '/support/support_bot.dart' show SupportBotPayment;
import '/support/support_text.dart';
import 'gift_catalog.dart';
import 'vip_motion.dart';

Future<void> showTipSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 520),
      backgroundColor: Colors.transparent,
      builder: (_) => const DonWidget(),
    );

/// Shared by VIP and the winning BINGO dialog. No transfer is made here.
class DonWidget extends StatefulWidget {
  const DonWidget({super.key});

  @override
  State<DonWidget> createState() => _DonWidgetState();
}

class _DonWidgetState extends State<DonWidget> {
  Future<GiftCatalog>? _catalog;
  final _amount = TextEditingController();
  GiftOption? _selected;
  int _currency = 0;
  bool _review = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _select(GiftOption? gift, {int? currency}) {
    FocusScope.of(context).unfocus();
    setState(() {
      _amount.clear();
      _selected = gift;
      if (currency != null) _currency = currency;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    return PopScope(
      canPop: !_review,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _review) setState(() => _review = false);
      },
      child: Padding(
        padding: MediaQuery.viewInsetsOf(context),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: tokens.vip.memberBackground,
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(tokens.radius.lg)),
            boxShadow: [tokens.shadow.md],
          ),
          child: SafeArea(
            top: false,
            child: FutureBuilder<GiftCatalog>(
              future: _catalog ??= GiftCatalog.load(),
              builder: _content,
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, AsyncSnapshot<GiftCatalog> snapshot) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final spacing = tokens.spacing;
    final strings = FFLocalizations.of(context);
    final catalog = snapshot.data;
    final method = catalog?.methods[_currency];
    final amount = method == null
        ? null
        : _selected?.amount(method) ?? method.parseCustom(_amount.text);
    final title = _review
        ? strings
            .getText('don_moncash_title')
            .replaceAll('{method}', method!.payment.name)
        : strings.getText('gift_choose');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            key: ValueKey(_review),
            padding: EdgeInsets.all(spacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _header(title),
                SizedBox(height: spacing.sm),
                if (snapshot.hasError) ...[
                  Text(strings.getText('gift_unavailable'),
                      style: theme.bodyMedium),
                  TextButton(
                    onPressed: () => setState(() => _catalog = null),
                    child: Text(strings.getText('story_retry')),
                  ),
                ] else if (catalog == null)
                  Padding(
                      padding: EdgeInsets.all(spacing.lg),
                      child: Center(
                          child:
                              CircularProgressIndicator(color: theme.primary)))
                else if (_review)
                  _GiftPayment(
                      method: method!, gift: _selected, amount: amount!)
                else ...[
                  if (catalog.methods.length > 1) ...[
                    _currencies(catalog),
                    SizedBox(height: spacing.md),
                  ],
                  _GiftGrid(
                    gifts: catalog.gifts,
                    method: method!,
                    selected: _selected,
                    onSelected: _select,
                  ),
                  if (catalog.customEnabled) ...[
                    SizedBox(height: spacing.md),
                    _customField(context, method),
                  ],
                ],
              ],
            ),
          ),
        ),
        if (!_review && method != null) _continueButton(method, amount != null),
      ],
    );
  }

  Widget _header(String title) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);
    return Row(children: [
      if (_review)
        IconButton(
          tooltip: strings.getText('gift_change'),
          icon: const Icon(Icons.arrow_back_rounded),
          color: theme.primaryText,
          onPressed: () => setState(() => _review = false),
        ),
      Expanded(
          child: Semantics(
              header: true,
              child: Text(title, style: tokens.vip.typography.heading(23)))),
      Tooltip(
        message: strings.getText('story_close'),
        child: FlutterFlowIconButton(
          buttonSize: kMinInteractiveDimension,
          borderRadius: tokens.radius.sm,
          icon: Icon(Icons.close_outlined, color: theme.primaryText),
          onPressed: () => Navigator.pop(context),
        ),
      ),
    ]);
  }

  Widget _currencies(GiftCatalog catalog) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    return SegmentedButton<int>(
      segments: [
        for (final (index, option) in catalog.methods.indexed)
          ButtonSegment(value: index, label: Text(option.currency)),
      ],
      selected: {_currency},
      onSelectionChanged: (value) {
        if (_currency != value.single) {
          _select(null, currency: value.single);
        }
      },
      style: SegmentedButton.styleFrom(
        textStyle: tokens.vip.typography.action,
        foregroundColor: theme.primaryText,
        selectedBackgroundColor: tokens.home.amethystGlow,
        selectedForegroundColor: theme.onPrimary,
        side: BorderSide(color: tokens.home.edge),
      ),
    );
  }

  Widget _continueButton(GiftMethod method, bool enabled) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final spacing = tokens.spacing;
    final strings = FFLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(spacing.md, 0, spacing.md, spacing.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
        child: FFButtonWidget(
          key: const ValueKey('gift-continue'),
          text: strings
              .getText('gift_next')
              .replaceAll('{method}', method.payment.name),
          showLoadingIndicator: false,
          options: FFButtonOptions(
            padding: EdgeInsets.symmetric(
                horizontal: spacing.md, vertical: spacing.sm),
            borderRadius: BorderRadius.circular(tokens.radius.full),
            color: theme.primary,
            disabledColor: tokens.home.surface.colors.first,
            disabledTextColor: tokens.home.mutedText,
            textStyle: theme.titleMedium.copyWith(color: theme.onPrimary),
            textAlign: TextAlign.center,
            maxLines: 3,
            elevation: 0,
          ),
          onPressed: !enabled
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  setState(() => _review = true);
                },
        ),
      ),
    );
  }

  Widget _customField(BuildContext context, GiftMethod method) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);
    final minimum = strings
        .getText('gift_minimum')
        .replaceAll('{price}', method.price(method.minimumMinor, strings));
    final typed = SupportBotPayment.parseAmount(_amount.text);
    final error = _amount.text.isEmpty
        ? null
        : typed == null
            ? strings.getText('gift_invalid')
            : typed < method.minimumMinor
                ? minimum
                : null;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(tokens.radius.md),
      borderSide: BorderSide(color: tokens.home.edge),
    );
    final highlight =
        border.copyWith(borderSide: BorderSide(color: theme.primary, width: 2));
    return TextField(
      controller: _amount,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      style: tokens.vip.typography.numeral(20),
      onTap: () => setState(() => _selected = null),
      onChanged: (_) => setState(() => _selected = null),
      decoration: InputDecoration(
        labelText: strings.getText('gift_custom'),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintText: minimum,
        hintStyle: theme.bodyMedium.copyWith(color: tokens.home.mutedText),
        labelStyle: theme.labelLarge.copyWith(color: theme.primaryText),
        errorText: error,
        errorMaxLines: 2,
        prefixIcon: Padding(
          padding: EdgeInsets.all(tokens.spacing.sm),
          child: Image.asset('assets/images/vip_gift.png',
              width: tokens.spacing.xl,
              height: tokens.spacing.xl,
              excludeFromSemantics: true),
        ),
        suffixText: _amount.text.isEmpty ? null : method.currency,
        suffixStyle:
            tokens.vip.typography.action.copyWith(color: tokens.vip.goldLight),
        border: border,
        enabledBorder: _amount.text.isEmpty ? border : highlight,
        focusedBorder: highlight,
        filled: true,
        fillColor: tokens.home.surface.colors.last,
      ),
    );
  }
}

class _GiftGrid extends StatelessWidget {
  const _GiftGrid(
      {required this.gifts,
      required this.method,
      required this.selected,
      required this.onSelected});
  final List<GiftOption> gifts;
  final GiftMethod method;
  final GiftOption? selected;
  final ValueChanged<GiftOption> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);
    final spacing = tokens.spacing;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final radius = BorderRadius.circular(tokens.radius.md);
    return LayoutBuilder(builder: (context, bounds) {
      final columns =
          ((bounds.maxWidth + spacing.sm) / (86 * scale + spacing.sm))
              .floor()
              .clamp(1, 3);
      final width = (bounds.maxWidth - (columns - 1) * spacing.sm) / columns;
      final size = (width * .66).clamp(56.0, 88.0);
      return Wrap(
        spacing: spacing.sm,
        runSpacing: spacing.sm,
        alignment: WrapAlignment.center,
        children: gifts.map((gift) {
          final active = gift == selected;
          final name = gift.name(strings);
          final price = method.price(gift.amount(method), strings);
          return Semantics(
            button: true,
            selected: active,
            inMutuallyExclusiveGroup: true,
            child: SizedBox(
              width: width,
              child: Material(
                type: MaterialType.transparency,
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: active ? tokens.vip.felt : tokens.home.surface,
                    borderRadius: radius,
                    border: Border.all(
                        color: active ? theme.primary : tokens.home.panelEdge,
                        width: active ? 2 : 1),
                  ),
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () => onSelected(gift),
                    child: Stack(alignment: Alignment.topRight, children: [
                      Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: spacing.xs, vertical: spacing.sm),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                  child: AnimatedScale(
                                scale: active ? 1.08 : 1,
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 160),
                                child: _GiftArt(gift.art, size),
                              )),
                              SizedBox(height: spacing.xs),
                              Text(name,
                                  textAlign: TextAlign.center,
                                  style: theme.titleSmall.copyWith(
                                      color: theme.primaryText, fontSize: 14)),
                              SizedBox(height: spacing.xs),
                              Text(price,
                                  textAlign: TextAlign.center,
                                  style: tokens.vip.typography
                                      .numeral(16)
                                      .copyWith(color: tokens.vip.goldLight)),
                            ]),
                      ),
                      if (active)
                        Padding(
                          padding: EdgeInsets.all(spacing.xs),
                          child: Icon(Icons.check_circle_rounded,
                              size: 20, color: theme.primary),
                        ),
                    ]),
                  ),
                ),
              ),
            ).vipActionFeedback(),
          );
        }).toList(),
      );
    });
  }
}

class _GiftArt extends StatelessWidget {
  const _GiftArt(this.art, this.size);
  final int art;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: ClipRect(
          child: FractionallySizedBox(
            widthFactor: 3,
            heightFactor: 2,
            alignment: Alignment((art % 3) - 1.0, art < 3 ? -1 : 1),
            child: Image.asset('assets/images/gifts.png',
                excludeFromSemantics: true),
          ),
        ),
      );
}

class _GiftPayment extends StatelessWidget {
  const _GiftPayment(
      {required this.method, required this.gift, required this.amount});
  final GiftMethod method;
  final GiftOption? gift;
  final int amount;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);
    String text(String key) =>
        strings.getText(key).replaceAll('{method}', method.payment.name);
    final spacing = tokens.spacing;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
          child: gift == null
              ? Image.asset('assets/images/vip_gift.png',
                  width: 88, height: 88, excludeFromSemantics: true)
              : _GiftArt(gift!.art, 88)),
      SizedBox(height: spacing.sm),
      Text(gift?.name(strings) ?? strings.getText('gift_custom'),
          style: theme.titleMedium, textAlign: TextAlign.center),
      Text(method.price(amount, strings),
          style: tokens.vip.typography
              .numeral(30)
              .copyWith(color: tokens.vip.goldLight),
          textAlign: TextAlign.center),
      SizedBox(height: spacing.md),
      Text(text('don_moncash_instruction'),
          style: theme.bodyMedium.copyWith(color: tokens.home.mutedText)),
      SizedBox(height: spacing.sm),
      Container(
        padding: EdgeInsets.all(spacing.md),
        decoration: tokens.home.panel,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(text('don_moncash_label'),
              style: theme.labelLarge.copyWith(color: tokens.home.mutedText)),
          SizedBox(height: spacing.xs),
          SelectableText(method.payment.account,
              style: tokens.vip.typography
                  .heading(20)
                  .copyWith(color: tokens.home.amethystGlow)),
          SizedBox(height: spacing.sm),
          Text(supportText(context, 'botPaymentRecipient'),
              style: theme.labelLarge.copyWith(color: tokens.home.mutedText)),
          SizedBox(height: spacing.xs),
          SelectableText(method.payment.recipient, style: theme.titleMedium),
        ]),
      ),
      SizedBox(height: spacing.md),
      Text(strings.getText('don_moncash_thanks'),
          textAlign: TextAlign.center,
          style: theme.bodySmall.copyWith(color: tokens.home.mutedText)),
    ]);
  }
}
