// Category name to icon.
import 'package:flutter/material.dart';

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

IconData categoryIcon(String name) => _icons[name] ?? Icons.sell_outlined;
