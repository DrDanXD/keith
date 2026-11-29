import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Night glass: near black, glass cards, one ice-blue signal color.
/// (The field is still called `gold` so every screen keeps compiling.)
class Glow {
  static const bg = Color(0xFF05070C);
  static const bg2 = Color(0xFF0A0E15);
  static const ink = Color(0xFFF2F5F8);
  static const haze = Color(0xFFC6CDD4);
  static const mist = Color(0xFF8B96A1);
  static const dim = Color(0xFF59636D);
  static const glass = Color(0x12FFFFFF);
  static const line = Color(0x16FFFFFF);
  static const gold = Color(0xFFA8D8FF);
  static const goldSoft = Color(0x1FA8D8FF);
  static const goldInk = Color(0xFF04121D);
  static const danger = Color(0xFFEE8A6E);
}

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: Glow.bg,
    colorScheme: const ColorScheme.dark(
      primary: Glow.gold,
      onPrimary: Glow.goldInk,
      secondary: Glow.haze,
      surface: Glow.bg2,
      onSurface: Glow.ink,
      error: Glow.danger,
    ),
  );
  String? family;
  try {
    family = GoogleFonts.getFont('Onest').fontFamily;
  } catch (_) {
    family = GoogleFonts.getFont('Inter').fontFamily; // fallback if Onest is missing
  }
  final TextTheme text = base.textTheme.apply(fontFamily: family);
  return base.copyWith(
    textTheme: text.apply(bodyColor: Glow.ink, displayColor: Glow.ink),
    appBarTheme: const AppBarTheme(backgroundColor: Glow.bg, elevation: 0, scrolledUnderElevation: 0),
    cardTheme: CardThemeData(
      color: Glow.glass,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Glow.line)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Glow.glass,
      hintStyle: const TextStyle(color: Glow.mist),
      labelStyle: const TextStyle(color: Glow.mist),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Glow.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Glow.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Glow.gold)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Glow.gold,
        foregroundColor: Glow.goldInk,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Glow.ink,
        side: const BorderSide(color: Glow.line),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Glow.glass,
      selectedColor: Glow.gold,
      side: const BorderSide(color: Glow.line),
      shape: const StadiumBorder(),
      labelStyle: const TextStyle(color: Glow.ink),
      secondaryLabelStyle: const TextStyle(color: Glow.goldInk),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Glow.bg2,
      indicatorColor: Glow.goldSoft,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, color: Glow.haze)),
    ),
    dividerColor: Glow.line,
    snackBarTheme: const SnackBarThemeData(backgroundColor: Glow.ink, contentTextStyle: TextStyle(color: Glow.bg)),
  );
}

/// Section label used across screens. Sentence case, no shouty caps.
class Label extends StatelessWidget {
  const Label(this.text, {super.key, this.color = Glow.mist});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(fontSize: 13, letterSpacing: -0.1, color: color == Glow.gold ? Glow.ink : Glow.haze, fontWeight: FontWeight.w600),
      );
}
