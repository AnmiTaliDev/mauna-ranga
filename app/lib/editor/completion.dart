import '../bridge/generated/api/document.dart';
import 'fountain_elements.dart';

final RegExp _locationPrefix = RegExp(
  r'^(int|ext|est|i/e)[./]',
  caseSensitive: false,
);
final RegExp _sceneNumber = RegExp(r'\s*#[^#]*#\s*$');

const List<String> scenePrefixes = <String>[
  'INT. ',
  'EXT. ',
  'INT./EXT. ',
  'EST. ',
];

const List<String> timesOfDay = <String>[
  'DAY',
  'NIGHT',
  'MORNING',
  'EVENING',
  'CONTINUOUS',
  'LATER',
];

const List<String> commonTransitions = <String>[
  'CUT TO:',
  'DISSOLVE TO:',
  'SMASH CUT TO:',
  'FADE IN:',
  'FADE OUT.',
];

const int builtInPrefixLength = 2;

const String _timeSeparator = ' - ';

class CompletionSession {
  const CompletionSession(this.lineStart, this.matches, this.index);

  final int lineStart;

  final List<String> matches;

  final int index;
}

List<String> completionCandidates(
  String text,
  List<FountainElement> elements,
  int exceptStart,
) {
  final Map<String, int> counts = <String, int>{};
  final Map<String, int> order = <String, int>{};
  for (final FountainElement element in elements) {
    if (element.start == exceptStart) {
      continue;
    }
    final String raw = text.substring(element.start, element.end);
    final String? entry = switch (element.kind) {
      ElementType.character => _characterName(raw),
      ElementType.sceneHeading => _location(raw),
      _ => null,
    };
    if (entry == null || entry.isEmpty) {
      continue;
    }
    counts[entry] = (counts[entry] ?? 0) + 1;
    order.putIfAbsent(entry, () => order.length);
  }
  return counts.keys.toList()..sort((String a, String b) {
    final int byCount = counts[b]!.compareTo(counts[a]!);
    return byCount != 0 ? byCount : order[a]!.compareTo(order[b]!);
  });
}

List<String> completionMatches(String prefix, List<String> candidates) {
  if (prefix.trim().isEmpty) {
    return <String>[];
  }
  final String upper = prefix.toUpperCase();
  if (prefix != upper && !_locationPrefix.hasMatch(prefix)) {
    return <String>[];
  }
  return <String>[
    for (final String candidate in candidates)
      if (candidate.startsWith(upper) && candidate != upper) candidate,
  ];
}

List<String> lineSuggestions(
  String line,
  String text,
  List<FountainElement> elements,
  int lineStart,
) {
  final List<String> times = _timeCandidates(line, text, elements, lineStart);
  final List<String> builtIn = line.trim().length < builtInPrefixLength
      ? <String>[]
      : <String>[
          for (final String match in completionMatches(line, <String>[
            ...scenePrefixes,
            ...commonTransitions,
          ]))
            if (match.trimRight() != line.toUpperCase()) match,
        ];
  return <String>{
    ...completionMatches(line, completionCandidates(text, elements, lineStart)),
    ...completionMatches(line, times),
    ...builtIn,
  }.toList();
}

List<String> _timeCandidates(
  String line,
  String text,
  List<FountainElement> elements,
  int lineStart,
) {
  final int dash = line.lastIndexOf(_timeSeparator);
  if (dash < 0 || !_locationPrefix.hasMatch(line)) {
    return <String>[];
  }
  final String head = line
      .substring(0, dash + _timeSeparator.length)
      .toUpperCase();
  final Set<String> times = <String>{};
  for (final FountainElement element in elements) {
    if (element.kind != ElementType.sceneHeading ||
        element.start == lineStart) {
      continue;
    }
    final String heading = _heading(text.substring(element.start, element.end));
    final int cut = heading.lastIndexOf(_timeSeparator);
    if (cut >= 0) {
      times.add(heading.substring(cut + _timeSeparator.length).trim());
    }
  }
  times.addAll(timesOfDay);
  return <String>[for (final String time in times) '$head$time'];
}

String _heading(String raw) {
  return raw.replaceFirst(_sceneNumber, '').trim().toUpperCase();
}

String _characterName(String raw) {
  String name = raw.startsWith('@') ? raw.substring(1) : raw;
  final int cut = name.indexOf(RegExp(r'[(^]'));
  if (cut >= 0) {
    name = name.substring(0, cut);
  }
  return name.trim().toUpperCase();
}

String? _location(String raw) {
  final String heading = _heading(raw);
  if (!_locationPrefix.hasMatch(heading)) {
    return null;
  }
  final int dash = heading.lastIndexOf(_timeSeparator);
  return (dash > 0 ? heading.substring(0, dash) : heading).trim();
}
