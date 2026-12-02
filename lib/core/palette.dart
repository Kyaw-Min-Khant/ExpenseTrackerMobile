// Design tokens: jade money surfaces, lacquer gold/red for warnings.
import 'package:flutter/material.dart';

abstract final class Palette {
  static const bg = Color(0xFFEEF2EF);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF0F1F1A);
  static const muted = Color(0xFF5E6E68);
  static const divider = Color(0xFFE3E9E5);
  static const accent = Color(0xFF0F6B57);
  static const accentSoft = Color(0xFFDDEFE8);

  // Wallet card: jade gradient, or lacquer red when over budget.
  static const hero = Color(0xFF0F5A49);
  static const heroDeep = Color(0xFF06302A);
  static const heroText = Color(0xFFB9E5D6);
  static const heroBar = Color(0xFF45E0A0);
  static const overHero = Color(0xFF8E1F18);
  static const overHeroDeep = Color(0xFF4A0F0B);
  static const overHeroText = Color(0xFFF6C9C3);

  // Budget status: text colour / bar colour.
  static const ok = Color(0xFF0F6B57);
  static const okBar = Color(0xFF1C9A78);
  static const warn = Color(0xFFA86F12);
  static const warnBar = Color(0xFFD99A26);
  static const warnSoft = Color(0xFFFBF0D8);
  static const over = Color(0xFFB3261E);
  static const overBar = Color(0xFFD63A2F);
  static const track = Color(0xFFE6ECE8);
}

/// Display face for titles and money figures.
const display = 'Bricolage';

/// Lines up digits in lists of amounts.
const tabular = [FontFeature.tabularFigures()];
