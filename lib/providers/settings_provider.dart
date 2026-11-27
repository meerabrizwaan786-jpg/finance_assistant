import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider extends ChangeNotifier {
  String? name;
  bool loaded = false;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    name = prefs.getString('user_name');
    loaded = true;
    notifyListeners();
  }

  Future<void> setName(String value) async {
    name = value.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name!);
    notifyListeners();
  }
}
