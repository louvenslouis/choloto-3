// ignore_for_file: overridden_fields, annotate_overrides

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract class FlutterFlowTheme {
  static FlutterFlowTheme of(BuildContext context) => DarkModeTheme();

  @Deprecated('Use primary instead')
  Color get primaryColor => primary;
  @Deprecated('Use secondary instead')
  Color get secondaryColor => secondary;
  @Deprecated('Use tertiary instead')
  Color get tertiaryColor => tertiary;

  late Color primary;
  late Color secondary;
  late Color tertiary;
  late Color alternate;
  late Color primaryText;
  late Color secondaryText;
  late Color primaryBackground;
  late Color secondaryBackground;
  late Color accent1;
  late Color accent2;
  late Color accent3;
  late Color accent4;
  late Color success;
  late Color warning;
  late Color error;
  late Color info;

  Color get onPrimary => const Color(0xFF000000);
  Color get onDecorative => const Color(0xFFFFFFFF);

  FFDesignTokens get designToken => FFDesignTokens(this);

  @Deprecated('Use displaySmallFamily instead')
  String get title1Family => displaySmallFamily;
  @Deprecated('Use displaySmall instead')
  TextStyle get title1 => typography.displaySmall;
  @Deprecated('Use headlineMediumFamily instead')
  String get title2Family => typography.headlineMediumFamily;
  @Deprecated('Use headlineMedium instead')
  TextStyle get title2 => typography.headlineMedium;
  @Deprecated('Use headlineSmallFamily instead')
  String get title3Family => typography.headlineSmallFamily;
  @Deprecated('Use headlineSmall instead')
  TextStyle get title3 => typography.headlineSmall;
  @Deprecated('Use titleMediumFamily instead')
  String get subtitle1Family => typography.titleMediumFamily;
  @Deprecated('Use titleMedium instead')
  TextStyle get subtitle1 => typography.titleMedium;
  @Deprecated('Use titleSmallFamily instead')
  String get subtitle2Family => typography.titleSmallFamily;
  @Deprecated('Use titleSmall instead')
  TextStyle get subtitle2 => typography.titleSmall;
  @Deprecated('Use bodyMediumFamily instead')
  String get bodyText1Family => typography.bodyMediumFamily;
  @Deprecated('Use bodyMedium instead')
  TextStyle get bodyText1 => typography.bodyMedium;
  @Deprecated('Use bodySmallFamily instead')
  String get bodyText2Family => typography.bodySmallFamily;
  @Deprecated('Use bodySmall instead')
  TextStyle get bodyText2 => typography.bodySmall;

  String get displayLargeFamily => typography.displayLargeFamily;
  bool get displayLargeIsCustom => typography.displayLargeIsCustom;
  TextStyle get displayLarge => typography.displayLarge;
  String get displayMediumFamily => typography.displayMediumFamily;
  bool get displayMediumIsCustom => typography.displayMediumIsCustom;
  TextStyle get displayMedium => typography.displayMedium;
  String get displaySmallFamily => typography.displaySmallFamily;
  bool get displaySmallIsCustom => typography.displaySmallIsCustom;
  TextStyle get displaySmall => typography.displaySmall;
  String get headlineLargeFamily => typography.headlineLargeFamily;
  bool get headlineLargeIsCustom => typography.headlineLargeIsCustom;
  TextStyle get headlineLarge => typography.headlineLarge;
  String get headlineMediumFamily => typography.headlineMediumFamily;
  bool get headlineMediumIsCustom => typography.headlineMediumIsCustom;
  TextStyle get headlineMedium => typography.headlineMedium;
  String get headlineSmallFamily => typography.headlineSmallFamily;
  bool get headlineSmallIsCustom => typography.headlineSmallIsCustom;
  TextStyle get headlineSmall => typography.headlineSmall;
  String get titleLargeFamily => typography.titleLargeFamily;
  bool get titleLargeIsCustom => typography.titleLargeIsCustom;
  TextStyle get titleLarge => typography.titleLarge;
  String get titleMediumFamily => typography.titleMediumFamily;
  bool get titleMediumIsCustom => typography.titleMediumIsCustom;
  TextStyle get titleMedium => typography.titleMedium;
  String get titleSmallFamily => typography.titleSmallFamily;
  bool get titleSmallIsCustom => typography.titleSmallIsCustom;
  TextStyle get titleSmall => typography.titleSmall;
  String get labelLargeFamily => typography.labelLargeFamily;
  bool get labelLargeIsCustom => typography.labelLargeIsCustom;
  TextStyle get labelLarge => typography.labelLarge;
  String get labelMediumFamily => typography.labelMediumFamily;
  bool get labelMediumIsCustom => typography.labelMediumIsCustom;
  TextStyle get labelMedium => typography.labelMedium;
  String get labelSmallFamily => typography.labelSmallFamily;
  bool get labelSmallIsCustom => typography.labelSmallIsCustom;
  TextStyle get labelSmall => typography.labelSmall;
  String get bodyLargeFamily => typography.bodyLargeFamily;
  bool get bodyLargeIsCustom => typography.bodyLargeIsCustom;
  TextStyle get bodyLarge => typography.bodyLarge;
  String get bodyMediumFamily => typography.bodyMediumFamily;
  bool get bodyMediumIsCustom => typography.bodyMediumIsCustom;
  TextStyle get bodyMedium => typography.bodyMedium;
  String get bodySmallFamily => typography.bodySmallFamily;
  bool get bodySmallIsCustom => typography.bodySmallIsCustom;
  TextStyle get bodySmall => typography.bodySmall;

  Typography get typography => ThemeTypography(this);
}

class DarkModeTheme extends FlutterFlowTheme {
  ThemeData get materialTheme => ThemeData(
        brightness: Brightness.dark,
        primaryColor: primary,
        colorScheme: ColorScheme.dark(
          primary: primary,
          onPrimary: onPrimary,
          surface: secondaryBackground,
          onSurface: primaryText,
        ),
        scaffoldBackgroundColor: primaryBackground,
        useMaterial3: false,
      );

  @Deprecated('Use primary instead')
  Color get primaryColor => primary;
  @Deprecated('Use secondary instead')
  Color get secondaryColor => secondary;
  @Deprecated('Use tertiary instead')
  Color get tertiaryColor => tertiary;

  late Color primary = const Color(0xFFEDB900);
  late Color secondary = const Color(0xFF39D2C0);
  late Color tertiary = const Color(0xFFEE8B60);
  late Color alternate = const Color(0xFFE0E3E7);
  late Color primaryText = const Color(0xFFFFFFFF);
  late Color secondaryText = const Color(0xFF57636C);
  late Color primaryBackground = const Color(0xFF000000);
  late Color secondaryBackground = const Color(0xFF1C1C1E);
  late Color accent1 = const Color(0x4C4B39EF);
  late Color accent2 = const Color(0x4D39D2C0);
  late Color accent3 = const Color(0x4DEE8B60);
  late Color accent4 = const Color(0xCCFFFFFF);
  late Color success = const Color(0xFF249689);
  late Color warning = const Color(0xFFF9CF58);
  late Color error = const Color(0xFFFF5963);
  late Color info = const Color(0xFFFFFFFF);
}

abstract class Typography {
  String get displayLargeFamily;
  bool get displayLargeIsCustom;
  TextStyle get displayLarge;
  String get displayMediumFamily;
  bool get displayMediumIsCustom;
  TextStyle get displayMedium;
  String get displaySmallFamily;
  bool get displaySmallIsCustom;
  TextStyle get displaySmall;
  String get headlineLargeFamily;
  bool get headlineLargeIsCustom;
  TextStyle get headlineLarge;
  String get headlineMediumFamily;
  bool get headlineMediumIsCustom;
  TextStyle get headlineMedium;
  String get headlineSmallFamily;
  bool get headlineSmallIsCustom;
  TextStyle get headlineSmall;
  String get titleLargeFamily;
  bool get titleLargeIsCustom;
  TextStyle get titleLarge;
  String get titleMediumFamily;
  bool get titleMediumIsCustom;
  TextStyle get titleMedium;
  String get titleSmallFamily;
  bool get titleSmallIsCustom;
  TextStyle get titleSmall;
  String get labelLargeFamily;
  bool get labelLargeIsCustom;
  TextStyle get labelLarge;
  String get labelMediumFamily;
  bool get labelMediumIsCustom;
  TextStyle get labelMedium;
  String get labelSmallFamily;
  bool get labelSmallIsCustom;
  TextStyle get labelSmall;
  String get bodyLargeFamily;
  bool get bodyLargeIsCustom;
  TextStyle get bodyLarge;
  String get bodyMediumFamily;
  bool get bodyMediumIsCustom;
  TextStyle get bodyMedium;
  String get bodySmallFamily;
  bool get bodySmallIsCustom;
  TextStyle get bodySmall;
}

class ThemeTypography extends Typography {
  ThemeTypography(this.theme);

  final FlutterFlowTheme theme;

  String get displayLargeFamily => 'Google sans flex';
  bool get displayLargeIsCustom => true;
  TextStyle get displayLarge => TextStyle(
        fontFamily: 'Google sans flex',
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 64.0,
      );
  String get displayMediumFamily => 'Google sans flex';
  bool get displayMediumIsCustom => true;
  TextStyle get displayMedium => TextStyle(
        fontFamily: 'Google sans flex',
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 44.0,
      );
  String get displaySmallFamily => 'Google sans flex';
  bool get displaySmallIsCustom => true;
  TextStyle get displaySmall => TextStyle(
        fontFamily: 'Google sans flex',
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 36.0,
      );
  String get headlineLargeFamily => 'Google sans flex';
  bool get headlineLargeIsCustom => true;
  TextStyle get headlineLarge => TextStyle(
        fontFamily: 'Google sans flex',
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 32.0,
      );
  String get headlineMediumFamily => 'Google sans flex';
  bool get headlineMediumIsCustom => true;
  TextStyle get headlineMedium => TextStyle(
        fontFamily: 'Google sans flex',
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 28.0,
      );
  String get headlineSmallFamily => 'Google sans flex';
  bool get headlineSmallIsCustom => true;
  TextStyle get headlineSmall => TextStyle(
        fontFamily: 'Google sans flex',
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 24.0,
      );
  String get titleLargeFamily => 'Google sans flex';
  bool get titleLargeIsCustom => true;
  TextStyle get titleLarge => TextStyle(
        fontFamily: 'Google sans flex',
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 20.0,
      );
  String get titleMediumFamily => 'Google sans flex';
  bool get titleMediumIsCustom => true;
  TextStyle get titleMedium => TextStyle(
        fontFamily: 'Google sans flex',
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 18.0,
      );
  String get titleSmallFamily => 'Google sans flex';
  bool get titleSmallIsCustom => true;
  TextStyle get titleSmall => TextStyle(
        fontFamily: 'Google sans flex',
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 16.0,
      );
  String get labelLargeFamily => 'Inter';
  bool get labelLargeIsCustom => false;
  TextStyle get labelLarge => GoogleFonts.inter(
        color: theme.secondaryText,
        fontWeight: FontWeight.normal,
        fontSize: 16.0,
      );
  String get labelMediumFamily => 'Inter';
  bool get labelMediumIsCustom => false;
  TextStyle get labelMedium => GoogleFonts.inter(
        color: theme.secondaryText,
        fontWeight: FontWeight.normal,
        fontSize: 14.0,
      );
  String get labelSmallFamily => 'Inter';
  bool get labelSmallIsCustom => false;
  TextStyle get labelSmall => GoogleFonts.inter(
        color: theme.secondaryText,
        fontWeight: FontWeight.normal,
        fontSize: 12.0,
      );
  String get bodyLargeFamily => 'Inter';
  bool get bodyLargeIsCustom => false;
  TextStyle get bodyLarge => GoogleFonts.inter(
        color: theme.primaryText,
        fontWeight: FontWeight.normal,
        fontSize: 16.0,
      );
  String get bodyMediumFamily => 'Inter';
  bool get bodyMediumIsCustom => false;
  TextStyle get bodyMedium => GoogleFonts.inter(
        color: theme.primaryText,
        fontWeight: FontWeight.normal,
        fontSize: 14.0,
      );
  String get bodySmallFamily => 'Inter';
  bool get bodySmallIsCustom => false;
  TextStyle get bodySmall => GoogleFonts.inter(
        color: theme.primaryText,
        fontWeight: FontWeight.normal,
        fontSize: 12.0,
      );
}

class FFDesignTokens {
  const FFDesignTokens(this.theme);
  final FlutterFlowTheme theme;
  FFSpacing get spacing => const FFSpacing();
  FFRadius get radius => const FFRadius();
  FFShadows get shadow => FFShadows(theme);
  FFBackgrounds get background => FFBackgrounds(theme);
  FFVipMaterials get vip => FFVipMaterials(theme);
  FFHomeMaterials get home => FFHomeMaterials(theme);
  FFBingoTicketMaterials get bingo => FFBingoTicketMaterials(theme);
}

/// The letterpress on the lacquered Bingo story ticket.
class FFBingoTicketMaterials {
  const FFBingoTicketMaterials(this.theme);
  final FlutterFlowTheme theme;

  TextStyle numeral(double size) => theme.displayLarge.copyWith(
        fontSize: size,
        height: 1,
        letterSpacing: -size * .025,
        fontWeight: FontWeight.w900,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontVariations: [
          const FontVariation.width(93),
          const FontVariation.slant(-10),
          FontVariation.opticalSize(size),
        ],
      );

  LinearGradient get goldFace => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          theme.onDecorative,
          theme.designToken.vip.goldLight,
          theme.warning,
          theme.designToken.home.membership.colors.first,
        ],
      );

  List<Shadow> get relief => [
        Shadow(
            color: theme.onPrimary.withValues(alpha: .82),
            offset: const Offset(1, 3),
            blurRadius: 3),
        Shadow(
            color: theme.designToken.vip.goldShade,
            offset: const Offset(0, 1.5)),
      ];
}

/// Sapphire glass, brushed gold and amethyst from the home artwork.
class FFHomeMaterials {
  const FFHomeMaterials(this.theme);
  final FlutterFlowTheme theme;

  static const _ink = Color(0xFF070C19);
  static const _sapphire = Color(0xFF102861);
  Color get heroGlow => const Color(0xFF417EFF);

  LinearGradient get hero => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_ink, Color(0xFF091833), _sapphire, Color(0xFF174BB6)],
        stops: [0.0, 0.38, 0.70, 1.0],
      );

  LinearGradient get membership => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFFD2962E),
          const Color(0xFFFFDF85),
          const Color(0xFFCA8C28),
          theme.warning,
        ],
        stops: const [0.0, 0.28, 0.56, 1.0],
      );

  LinearGradient get chance => hero;

  Color get amethystGlow => const Color(0xFFD295FF);

  LinearGradient get vipAmethyst => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF4B1D77),
          Color(0xFF92379C),
          Color(0xFF5D1971),
          Color(0xFFA42A88),
        ],
        stops: [0.0, 0.40, 0.63, 1.0],
      );

  LinearGradient get surface => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1B2943), Color(0xFF0D1628)],
      );

  Color get edge => const Color(0xFF425472);
  Color get panelEdge => edge.withValues(alpha: .55);

  BoxDecoration get panel => BoxDecoration(
        gradient: surface,
        border: Border.all(color: panelEdge),
        borderRadius: BorderRadius.circular(theme.designToken.radius.md),
      );

  // Éclat uses the bright end of each ramp to light the artwork.
  // Keep copy on the darker half of the amethyst and sapphire backgrounds.
  List<Color> get purplePrism => const [
        Color(0xFF290963),
        Color(0xFF5913AC),
        Color(0xFF9923F5),
        Color(0xFFFF3BAD)
      ];
  List<Color> get bluePrism => const [
        Color(0xFF081C55),
        Color(0xFF143DB2),
        Color(0xFF1D70F6),
        Color(0xFF47EAFF)
      ];
  List<Color> get foil => [
        theme.onDecorative,
        theme.designToken.vip.goldLight,
        const Color(0xFFFFE153),
        const Color(0xFFFFB204),
        const Color(0xFFDA6A08)
      ];
  BoxDecoration get eclatPanel => BoxDecoration(
      borderRadius: BorderRadius.circular(theme.designToken.radius.md),
      border: Border.all(color: heroGlow.withValues(alpha: .38)),
      gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(heroGlow, surface.colors.first, .83)!,
            surface.colors.last,
            Color.lerp(heroGlow, surface.colors.last, .82)!
          ]));

  Color get mutedText => const Color(0xFFB9C4D9);
  Color get videoAccent => const Color(0xFFFF8793);
  Color get statsAccent => theme.warning;
  Color get tchalaAccent => const Color(0xFF70E4C3);
  Color get historyAccent => const Color(0xFFD7AEFF);
}

/// Type roles shared by the member pass, predictions and subscription offer.
class FFVipTypography {
  const FFVipTypography(this.theme);
  final FlutterFlowTheme theme;

  TextStyle heading(double size) => theme.headlineSmall.copyWith(
        fontSize: size,
        fontWeight: const FontWeight(730),
        fontVariations: [FontVariation.opticalSize(size)],
        letterSpacing: -size * .018,
        height: 1.12,
      );

  // The font's width axis narrows each figure without changing its height.
  // Tabular advances keep leading zeroes and equal-length selections aligned.
  TextStyle numeral(double size) => theme.displaySmall.copyWith(
        fontSize: size,
        fontWeight: const FontWeight(740),
        fontVariations: [
          const FontVariation.width(78),
          FontVariation.opticalSize(size),
        ],
        fontFeatures: const [FontFeature.tabularFigures()],
        letterSpacing: 0,
        height: 1.12,
      );

  TextStyle pairSeparator(TextStyle numeral) =>
      numeral.copyWith(fontWeight: FontWeight.w400, letterSpacing: .4);

  TextStyle posterNumber(double size) => numeral(size).copyWith(
        fontWeight: const FontWeight(665),
        fontVariations: [
          const FontVariation.width(83),
          FontVariation.opticalSize(size),
        ],
        shadows: [
          Shadow(
              color: theme.primaryBackground.withValues(alpha: .7),
              offset: const Offset(0, 2),
              blurRadius: 4)
        ],
      );

  TextStyle category({required bool compact}) {
    final size = compact ? 15.0 : 18.0;
    return theme.titleSmall.copyWith(
      fontSize: size,
      fontWeight: const FontWeight(680),
      fontVariations: [FontVariation.opticalSize(size)],
      letterSpacing: .75,
      height: 1.18,
    );
  }

  TextStyle posterTitle({required bool compact}) {
    final size = compact ? 18.0 : 23.0;
    final vip = theme.designToken.vip;
    return theme.titleSmall.copyWith(
      color: vip.goldLight,
      fontSize: size,
      fontWeight: const FontWeight(850),
      fontVariations: [
        FontVariation.opticalSize(size),
        const FontVariation.width(87),
        const FontVariation.slant(-10),
      ],
      letterSpacing: .45,
      height: 1.12,
      shadows: [Shadow(color: vip.illustrationInk, offset: const Offset(0, 1))],
    );
  }

  TextStyle predictionTitle({required bool compact, required bool narrow}) {
    final size = narrow
        ? 14.0
        : compact
            ? 15.0
            : 18.0;
    final vip = theme.designToken.vip;
    return theme.titleSmall.copyWith(
      color: vip.goldLight,
      fontSize: size,
      fontWeight: const FontWeight(620),
      fontVariations: [
        FontVariation.opticalSize(size),
        FontVariation.width(narrow ? 82 : 90),
      ],
      letterSpacing: narrow ? .65 : size * .084,
      height: 1.12,
      shadows: [
        Shadow(
            color: vip.illustrationInk,
            offset: const Offset(0, 1),
            blurRadius: 2)
      ],
    );
  }

  TextStyle posterSign(TextStyle digits, String sign) =>
      pairSeparator(digits).copyWith(
        color: theme.designToken.vip.goldLight,
        fontSize: digits.fontSize! * (sign == '*' ? .95 : .68),
        fontWeight: FontWeight.w600,
      );

  TextStyle get market => GoogleFonts.inter(
        textStyle: theme.labelSmall,
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        letterSpacing: .35,
        height: 1.2,
      );

  TextStyle get supporting => GoogleFonts.inter(
        textStyle: theme.bodyMedium,
        fontWeight: FontWeight.w500,
        height: 1.35,
      );

  TextStyle get action => GoogleFonts.inter(
        textStyle: theme.labelMedium,
        fontWeight: FontWeight.w600,
        letterSpacing: .1,
        height: 1.25,
      );
}

// Lighting accents matched to the existing VIP still lifes.
enum FFVipJewel {
  tourmaline(Color(0xFFBC438E)),
  aquamarine(Color(0xFF289DAD)),
  sapphire(Color(0xFF6576D8)),
  ruby(Color(0xFFCD476F)),
  amethyst(Color(0xFF9B5EE0)),
  emerald(Color(0xFF35A378)),
  amber(Color(0xFFD98746));

  const FFVipJewel(this.light);
  final Color light;
}

// Casino materials requested for VIP. Keep this feature palette here so cards,
// number plaques and chips share one finish without changing the base themes.
class FFVipMaterials {
  const FFVipMaterials(this.theme);
  final FlutterFlowTheme theme;
  FFVipTypography get typography => FFVipTypography(theme);

  // Established CHOLOTO VIP purple, also used by the home membership artwork.
  Color get _vipPurple => const Color(0xFF5D2A78);
  Color get goldLight => Color.lerp(theme.primary, theme.onDecorative, 0.70)!;
  Color get goldShade => Color.lerp(theme.primary, theme.onPrimary, 0.48)!;
  Color get ornament => goldLight.withValues(alpha: 0.08);
  Color get numberText => goldLight;

  Color get illustrationBorder =>
      theme.designToken.home.amethystGlow.withValues(alpha: .32);

  Color get illustrationInk =>
      Color.lerp(_vipPurple, theme.primaryBackground, .80)!;

  Color posterGround(FFVipJewel jewel) {
    final base = Color.lerp(
        theme.designToken.home.vipAmethyst.colors.first, jewel.light, .35)!;
    return Color.lerp(base, illustrationInk, .24)!;
  }

  // Neutral midnight under the numerals, coloured reflections near the jewel.
  LinearGradient posterVelvet(FFVipJewel jewel) {
    final ink =
        Color.lerp(theme.designToken.background.home, illustrationInk, .36)!;
    return LinearGradient(
      begin: const Alignment(-.85, -1.2),
      end: const Alignment(.9, .9),
      colors: [
        Color.lerp(ink, jewel.light, .25)!,
        Color.lerp(ink, jewel.light, .05)!,
        Color.lerp(ink, jewel.light, .14)!,
        Color.lerp(ink, jewel.light, .4)!,
      ],
      stops: const [0, .40, .68, 1],
    );
  }

  Color get champagne => Color.lerp(
      theme.designToken.home.membership.colors.first, goldLight, .58)!;

  static const silkAsset = 'assets/images/vip_predictions/amethyst_silk.webp';

  Color get canopy => Color.lerp(
      illustrationInk, theme.designToken.home.vipAmethyst.colors.first, .18)!;

  LinearGradient get memberBackground => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          canopy,
          theme.designToken.background.home,
          theme.primaryBackground,
        ],
        stops: const [0, .34, 1],
      );

  LinearGradient get medallion => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [champagne, goldLight, goldShade, champagne, goldLight],
        stops: const [0, .24, .54, .81, 1],
      );

  LinearGradient predictionEdge(FFVipJewel jewel) {
    final reflection = Color.lerp(champagne, jewel.light, .54)!;
    return LinearGradient(
      begin: const Alignment(-1, -.45),
      end: const Alignment(1, .55),
      colors: [
        champagne.withValues(alpha: .82),
        reflection.withValues(alpha: .50),
        jewel.light.withValues(alpha: .30),
        reflection.withValues(alpha: .44),
        goldLight.withValues(alpha: .88),
        reflection.withValues(alpha: .4),
      ],
      stops: const [0, .16, .48, .79, .94, 1],
    );
  }

  LinearGradient posterLight(FFVipJewel jewel) {
    final violet = theme.designToken.home.vipAmethyst.colors.first;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(violet, jewel.light, .46)!.withValues(alpha: .72),
        posterGround(jewel).withValues(alpha: .42),
        violet.withValues(alpha: 0),
      ],
      stops: const [0, .31, .70],
    );
  }

  LinearGradient posterRim(FFVipJewel jewel) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(theme.onDecorative, jewel.light, .45)!,
          jewel.light.withValues(alpha: .55),
          illustrationBorder,
          jewel.light.withValues(alpha: .70),
          Color.lerp(goldLight, jewel.light, .42)!,
        ],
        stops: const [0, .18, .48, .76, 1],
      );

  /// The engraved member pass and offer share the home amethyst texture.
  BoxDecoration get pass {
    final tokens = theme.designToken;
    final amethyst = tokens.home.vipAmethyst.colors;
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          Color.lerp(amethyst.first, tokens.background.home, .75)!,
          Color.lerp(amethyst.first, tokens.background.home, .28)!,
          Color.lerp(amethyst[1], amethyst.first, .5)!,
        ],
        stops: const [0, .53, 1],
      ),
      image: const DecorationImage(
        image: AssetImage('assets/images/home/amethyst.webp'),
        fit: BoxFit.cover,
        alignment: Alignment.centerRight,
        opacity: .28,
      ),
      border:
          Border.all(color: tokens.home.amethystGlow.withValues(alpha: .46)),
      borderRadius: BorderRadius.circular(tokens.radius.lg),
    );
  }

  LinearGradient get felt => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(_vipPurple, theme.secondaryBackground, 0.25)!,
          Color.lerp(_vipPurple, theme.primaryBackground, 0.67)!,
          Color.lerp(_vipPurple, theme.primaryBackground, 0.82)!
        ],
        stops: const [0.0, 0.55, 1.0],
      );

  LinearGradient get gold => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [goldLight, theme.primary, goldShade, theme.primary, goldLight],
        stops: const [0.0, 0.28, 0.55, 0.78, 1.0],
      );

  // A translucent satin inset follows the card's hue, without a separate
  // black-and-gold frame competing with the outer metallic card edge.
  Color get plaqueEdge => goldLight.withValues(alpha: 0.20);
  Color get badgeFill => theme.primaryText.withValues(alpha: 0.045);
  Color get badgeEdge => goldLight.withValues(alpha: 0.25);

  LinearGradient get plaque => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          for (var i = 0; i < felt.colors.length; i++)
            Color.alphaBlend(
              goldLight.withValues(alpha: i == 0 ? 0.09 : 0.04),
              felt.colors[i],
            ),
        ],
        stops: felt.stops,
      );

  RadialGradient get chip => RadialGradient(
        center: const Alignment(-0.4, -0.6),
        radius: 1.1,
        colors: [goldLight, theme.primary, goldShade],
        stops: const [0.0, 0.65, 1.0],
      );
}

class FFBackgrounds {
  const FFBackgrounds(this.theme);
  final FlutterFlowTheme theme;

  Color get home => FFHomeMaterials._ink;

  BoxDecoration pageHeader({bool vip = false}) {
    final tone = vip
        ? theme.designToken.home.vipAmethyst.colors.first
        : FFHomeMaterials._sapphire;
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [tone.withValues(alpha: .82), tone.withValues(alpha: 0)],
      ),
    );
  }

  LinearGradient get homeGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          home,
          Color.lerp(home, FFHomeMaterials._sapphire, 0.22)!,
          theme.primaryBackground,
        ],
        stops: const [0.0, 0.58, 1.0],
      );
}

class FFSpacing {
  const FFSpacing();
  double get xs => 4.0;
  double get sm => 8.0;
  double get md => 16.0;
  double get lg => 24.0;
  double get xl => 32.0;
}

class FFRadius {
  const FFRadius();
  double get sm => 8.0;
  double get md => 16.0;
  double get lg => 24.0;
  double get full => 9999.0;
}

class FFShadows {
  const FFShadows(this.theme);
  final FlutterFlowTheme theme;
  BoxShadow get medalGlow => BoxShadow(
      color: theme.designToken.home.purplePrism[2].withValues(alpha: .27),
      blurRadius: 24,
      offset: const Offset(0, 6));
  BoxShadow tabGlow(Color accent) =>
      BoxShadow(color: accent.withValues(alpha: .25), blurRadius: 14);
  BoxShadow ball(double size) => BoxShadow(
      blurRadius: size * .071,
      offset: Offset(0, size * .05),
      color: theme.onPrimary.withValues(alpha: .45));
  BoxShadow goldEdge(double scale) => BoxShadow(
      color: theme.designToken.home.foil.last, offset: Offset(0, 2 * scale));
  BoxShadow get sm => const BoxShadow(
      blurRadius: 3.0,
      color: const Color(0x1A000000),
      offset: const Offset(0.0, 1.0),
      spreadRadius: 0.0);
  BoxShadow get md => const BoxShadow(
      blurRadius: 6.0,
      color: const Color(0x1A000000),
      offset: const Offset(0.0, 3.0),
      spreadRadius: 0.0);
  BoxShadow get lg => const BoxShadow(
      blurRadius: 15.0,
      color: const Color(0x1A000000),
      offset: const Offset(0.0, 8.0),
      spreadRadius: 0.0);
  BoxShadow get xl => const BoxShadow(
      blurRadius: 25.0,
      color: const Color(0x1A000000),
      offset: const Offset(0.0, 16.0),
      spreadRadius: 0.0);
}

extension TextStyleHelper on TextStyle {
  TextStyle override({
    TextStyle? font,
    String? fontFamily,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    FontStyle? fontStyle,
    bool useGoogleFonts = false,
    TextDecoration? decoration,
    double? lineHeight,
    List<Shadow>? shadows,
    String? package,
  }) {
    if (useGoogleFonts && fontFamily != null && fontFamily.isNotEmpty) {
      font = GoogleFonts.getFont(fontFamily,
          fontWeight: fontWeight ?? this.fontWeight,
          fontStyle: fontStyle ?? this.fontStyle);
    }

    return font != null
        ? font.copyWith(
            color: color ?? this.color,
            fontSize: fontSize ?? this.fontSize,
            letterSpacing: letterSpacing ?? this.letterSpacing,
            fontWeight: fontWeight ?? this.fontWeight,
            fontStyle: fontStyle ?? this.fontStyle,
            decoration: decoration,
            height: lineHeight,
            shadows: shadows,
          )
        : copyWith(
            fontFamily: fontFamily,
            package: package,
            color: color,
            fontSize: fontSize,
            letterSpacing: letterSpacing,
            fontWeight: fontWeight,
            fontStyle: fontStyle,
            decoration: decoration,
            height: lineHeight,
            shadows: shadows,
          );
  }
}
