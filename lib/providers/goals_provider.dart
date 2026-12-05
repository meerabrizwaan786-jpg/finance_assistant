import 'package:flutter/foundation.dart';
import '../data/planning_repository.dart';
import '../models/goal.dart';

class GoalsProvider extends ChangeNotifier {
  final _repo = PlanningRepository();
  List<Goal> _goals = [];

  List<Goal> get goals => _goals;

  int get totalSaved => _goals.fold(0, (s, g) => s + g.saved);

  void clear() {
    _goals = [];
    notifyListeners();
  }

  Future<void> load() async {
    _goals = await _repo.getGoals();
    notifyListeners();
  }

  Future<void> add(String name, int target) async {
    await _repo.insertGoal(Goal(name: name.trim(), target: target, created: DateTime.now()));
    await load();
  }

  /// Positive amount adds money, negative amount withdraws. Never below zero.
  Future<void> changeSaved(Goal g, int amount) async {
    final newSaved = g.saved + amount;
    await _repo.updateSaved(g.id!, newSaved < 0 ? 0 : newSaved);
    await load();
  }

  Future<void> remove(Goal g) async {
    await _repo.deleteGoal(g.id!);
    await load();
  }
}
