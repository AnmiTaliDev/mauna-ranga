import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'completion.dart';

const int suggestionLimit = 6;

class SuggestionController extends ChangeNotifier {
  CompletionSession? _session;
  int _highlighted = 0;
  bool _navigated = false;

  bool get visible => _session != null;

  int get highlighted => _highlighted;

  bool get navigated => _navigated;

  List<String> get items {
    final List<String> matches = _session?.matches ?? <String>[];
    return matches.sublist(0, math.min(matches.length, suggestionLimit));
  }

  CompletionSession? sessionAt(int index) {
    final CompletionSession? session = _session;
    return session == null
        ? null
        : CompletionSession(session.lineStart, session.matches, index);
  }

  void show(CompletionSession? session) {
    if (session == null && _session == null) {
      return;
    }
    _session = session;
    _highlighted = 0;
    _navigated = false;
    notifyListeners();
  }

  void hide() => show(null);

  void move(int delta) {
    final int count = items.length;
    if (count == 0) {
      return;
    }
    _highlighted = (_highlighted + delta) % count;
    _navigated = true;
    notifyListeners();
  }

  void reposition() {
    if (visible) {
      notifyListeners();
    }
  }
}
