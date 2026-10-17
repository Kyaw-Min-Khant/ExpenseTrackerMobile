// Design tokens from the UI canvas.
import 'package:flutter/material.dart';

abstract final class Palette {
  static const bg = Color(0xFFF4F6F4);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF10201C);
  static const muted = Color(0xFF55625E);
  static const divider = Color(0xFFE2E7E4);
  static const accent = Color(0xFF0F766E);
  static const accentSoft = Color(0xFFE3F1EE);
  static const hero = Color(0xFF0E3B36);
  static const heroText = Color(0xFFBFE3DC);
  static const heroBar = Color(0xFF6FD3C1);
  static const overHero = Color(0xFF4A1410);
  static const overHeroText = Color(0xFFF6C9C3);

  // Budget status: text colour / bar colour.
  static const ok = Color(0xFF0F766E);
  static const okBar = Color(0xFF14958A);
  static const warn = Color(0xFFB45309);
  static const warnBar = Color(0xFFD97706);
  static const warnSoft = Color(0xFFFCEFD9);
  static const over = Color(0xFFB42318);
  static const overBar = Color(0xFFD92D20);
  static const track = Color(0xFFEAEFEC);
}
