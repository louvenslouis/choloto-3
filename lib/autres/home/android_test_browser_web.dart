import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

// defaultTargetPlatform also maps unknown browser platforms to Android.
bool get canOfferPlayTest =>
    ui_web.browser.operatingSystem == ui_web.OperatingSystem.android &&
    web.window.navigator.onLine;
