import 'package:flutter/material.dart';

class AppColors {
  // Primary palette (warm green theme)
  static const Color primaryLight = Color(0xFF66BB6A);
  static const Color primaryDark = Color(0xFF81C784);
  static const Color onPrimaryLight = Colors.white;

  // Secondary palette
  static const Color secondaryLight = Color(0xFF26A69A);
  static const Color secondaryDark = Color(0xFF4DB6AC);

  // Background
  static const Color backgroundLight = Color(0xFFF5F5F5);
  static const Color backgroundDark = Color(0xFF121212);

  // Surface
  static const Color surfaceLight = Colors.white;
  static const Color surfaceDark = Color(0xFF1E1E1E);

  // Income / Expense
  static const Color incomeLight = Color(0xFF4CAF50);
  static const Color expenseLight = Color(0xFFEF5350);
  static const Color incomeDark = Color(0xFF66BB6A);
  static const Color expenseDark = Color(0xFFE57373);

  // Category colors
  static const Map<String, Color> categoryColors = {
    'food': Color(0xFFFF7043),
    'transport': Color(0xFF42A5F5),
    'shopping': Color(0xFFEC407A),
    'entertainment': Color(0xFFAB47BC),
    'medical': Color(0xFFEF5350),
    'bill': Color(0xFF26A69A),
    'salary': Color(0xFF66BB6A),
    'asset': Color(0xFF5C6BC0),
    'other': Color(0xFF78909C),
  };

  static Color getCategoryColor(String categoryId) {
    return categoryColors[categoryId] ?? const Color(0xFF78909C);
  }
}
