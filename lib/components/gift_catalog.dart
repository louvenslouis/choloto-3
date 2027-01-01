import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '/flutter_flow/internationalization.dart';
import '/support/support_bot.dart';
import '/support/support_bot_repository.dart';

const giftSettingsPath = 'giftSettings/config';

int _minor(dynamic value) {
  if (value is! int || value < 1 || value > 999999999) {
    throw const FormatException('gift-amount');
  }
  return value;
}

String _label(dynamic value, int max) {
  if (value is! String || value.trim().isEmpty || value.length > max) {
    throw const FormatException('gift-label');
  }
  return value.trim();
}

class GiftMethod {
  GiftMethod(this.payment, this.minimumMinor);

  final SupportBotPayment payment;
  String get currency => payment.currency;
  final int minimumMinor;

  int? parseCustom(String input) {
    final amount = SupportBotPayment.parseAmount(input);
    return amount != null && amount >= minimumMinor ? amount : null;
  }

  String price(int minor, FFLocalizations strings) {
    final format =
        NumberFormat.decimalPattern(strings.languageCode == 'en' ? 'en' : 'fr')
          ..minimumFractionDigits = minor % 100 == 0 ? 0 : 2
          ..maximumFractionDigits = 2;
    return '${format.format(minor / 100)} $currency';
  }
}

class GiftOption {
  GiftOption(Map data)
      : art = data['art'] as int,
        _fr = _label(data['fr'], 40),
        _en = _label(data['en'], 40),
        _cr = _label(data['cr'], 40),
        _htg = _minor(data['htgMinor']),
        _usd = _minor(data['usdMinor']) {
    if (art < 0 || art > 5) throw const FormatException('gift-art');
  }

  final int art;
  final String _fr, _en, _cr;
  final int _htg, _usd;

  String name(FFLocalizations strings) =>
      strings.getVariableText(frText: _fr, enText: _en, crText: _cr);
  int amount(GiftMethod payment) => payment.currency == 'HTG' ? _htg : _usd;
}

class GiftCatalog {
  GiftCatalog._(Map data, this.methods)
      : customEnabled = data['customEnabled'] as bool,
        gifts = [
          for (final item in data['gifts'] as List)
            if (item['enabled'] == true) GiftOption(item as Map),
        ] {
    if (methods.isEmpty ||
        (data['gifts'] as List).length != 6 ||
        (gifts.isEmpty && !customEnabled)) {
      throw const FormatException('gift-catalog');
    }
  }

  final bool customEnabled;
  final List<GiftMethod> methods;
  final List<GiftOption> gifts;

  // Resolve once per opening, using the same published accounts as VIP.
  // Never substitute another account for an explicit dashboard selection.
  static Future<GiftCatalog> load() async {
    final (snapshot, bot) = await (
      FirebaseFirestore.instance
          .doc(giftSettingsPath)
          .get(const GetOptions(source: Source.server)),
      SupportBotRepository().load(),
    ).wait;
    final data = snapshot.data() ??
        jsonDecode(await rootBundle.loadString('assets/jsons/gifts.json'))
            as Map;
    final methods = <GiftMethod>[];
    for (final code in ['htg', 'usd']) {
      final config = data[code] as Map;
      if (config['enabled'] != true) continue;
      final id = _label(config['paymentMethodId'], 80);
      var payment = bot.payment(id);
      // Older dashboards assigned UUIDs even to MonCash. Only infer a unique
      // match for the initial catalog, before an administrator saves it.
      if (!snapshot.exists && id == 'moncash' && payment == null) {
        final matches = bot.paymentMethods.where((m) =>
            m.enabled &&
            m.currency == 'HTG' &&
            m.name.trim().toLowerCase() == 'moncash');
        if (matches.length == 1) payment = matches.single;
      }
      if (payment != null &&
          payment.enabled &&
          payment.currency == code.toUpperCase()) {
        methods.add(GiftMethod(payment, _minor(config['minimumMinor'])));
      }
    }
    return GiftCatalog._(data, methods);
  }
}
