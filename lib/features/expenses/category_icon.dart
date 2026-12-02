// Category name to icon and colour.
import 'package:flutter/material.dart';

import '../../core/palette.dart';

const _icons = {
  'FOOD': Icons.restaurant_outlined,
  'TRANSPORT': Icons.directions_car_outlined,
  'HOUSING': Icons.home_outlined,
  'SHOPPING': Icons.shopping_bag_outlined,
  'HEALTH': Icons.local_hospital_outlined,
  'ENTERTAINMENT': Icons.movie_outlined,
  'EDUCATION': Icons.school_outlined,
  'UTILITIES': Icons.bolt_outlined,
};

const _colors = {
  'FOOD': Color(0xFFC27A0E), // saffron
  'TRANSPORT': Color(0xFF2B7BB9), // sky
  'HOUSING': Color(0xFFA4553A), // clay
  'SHOPPING': Color(0xFF8E3F7E), // plum
  'HEALTH': Color(0xFFC2415B), // rose
  'ENTERTAINMENT': Color(0xFF6A4FBF), // violet
  'EDUCATION': Color(0xFF1F8A8A), // teal
  'UTILITIES': Color(0xFFB08A12), // amber
};

IconData categoryIcon(String name) => _icons[name] ?? Icons.sell_outlined;

/// Custom categories share the jade accent.
Color categoryColor(String name) => _colors[name] ?? Palette.accent;

/// Tinted circle with the category icon, used in every list.
class CategoryBadge extends StatelessWidget {
  const new(this.name, {super.key, this.size = 40});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = categoryColor(name);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.withValues(alpha: 0.13), shape: BoxShape.circle),
      child: Icon(categoryIcon(name), size: size / 2, color: c),
    );
  }
}
