import 'package:flutter/foundation.dart';
import 'package:ftg_core/ftg_core.dart';

/// A game the table screen is showing, local or online.
abstract class GameSession extends ChangeNotifier {
  TableView? get view;
  String? get error;

  /// Result lines to show when the game ends (rating changes, etc.).
  List<String> get resultNotes => const [];

  void play(String moveId);

  /// Starts another game with the same settings, if possible.
  bool get canRematch => false;
  void rematch() {}
}
