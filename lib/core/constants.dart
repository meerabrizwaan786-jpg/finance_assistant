import 'package:flutter/material.dart';

class CategoryInfo {
  final String name;
  final IconData icon;
  final Color color;
  const CategoryInfo(this.name, this.icon, this.color);
}

const expenseCategories = [
  CategoryInfo('Food', Icons.restaurant, Color(0xFFEF6C00)),
  CategoryInfo('Transport', Icons.directions_bus, Color(0xFF1565C0)),
  CategoryInfo('Shopping', Icons.shopping_bag, Color(0xFF8E24AA)),
  CategoryInfo('Bills', Icons.receipt_long, Color(0xFFC62828)),
  CategoryInfo('Education', Icons.school, Color(0xFF00838F)),
  CategoryInfo('Health', Icons.local_hospital, Color(0xFF2E7D32)),
  CategoryInfo('Entertainment', Icons.movie, Color(0xFFD81B60)),
  CategoryInfo('Other', Icons.category, Color(0xFF757575)),
];

const incomeCategories = [
  CategoryInfo('Salary', Icons.work, Color(0xFF2E7D32)),
  CategoryInfo('Pocket Money', Icons.wallet, Color(0xFF00796B)),
  CategoryInfo('Freelance', Icons.laptop, Color(0xFF3949AB)),
  CategoryInfo('Gift', Icons.card_giftcard, Color(0xFFD81B60)),
  CategoryInfo('Other Income', Icons.attach_money, Color(0xFF757575)),
];

CategoryInfo categoryInfo(String name) {
  for (final c in [...expenseCategories, ...incomeCategories]) {
    if (c.name == name) return c;
  }
  return const CategoryInfo('Other', Icons.category, Color(0xFF757575));
}
