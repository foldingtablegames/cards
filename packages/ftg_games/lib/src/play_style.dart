/// Play styles for computer players in poker games (#96).
///
/// A [PlayStyle] is a set of named attributes, each a number from 0 to 1,
/// that nudges how a computer player bets. 0.5 is the neutral, sensible
/// default for every attribute, so a style with every attribute at 0.5 plays
/// like a plain rational player. The decisions themselves stay grounded in
/// hand strength and pot odds (see `poker_brain.dart`); a style only moves the
/// thresholds within limits, so no style plays foolishly.
///
/// Styles are written in a plain `.conf` file that server administrators can
/// read and edit (see [PlayStyleBook.parse] and [defaultPlayStylesConf]).
library;

/// One tunable attribute of a play style.
class PlayStyleAttribute {
  /// The key in the `.conf` file, `category.name`.
  final String key;

  /// A short label for the editor, e.g. "Aggression".
  final String label;

  /// What 0 and 1 mean, for the `.conf` file and the editor.
  final String low;
  final String high;

  const PlayStyleAttribute(this.key, this.label, this.low, this.high);

  String get category => key.split('.').first;
}

/// Every attribute a play style has, grouped by category in this order.
const playStyleAttributes = <PlayStyleAttribute>[
  PlayStyleAttribute(
    'hands.tightness',
    'Hand selection',
    'plays almost any hand',
    'plays only strong hands',
  ),
  PlayStyleAttribute(
    'betting.aggression',
    'Aggression',
    'checks and calls',
    'bets and raises whenever it has a reason',
  ),
  PlayStyleAttribute(
    'betting.bet_size',
    'Bet size',
    'small bets, about a third of the pot',
    'big bets, about the pot or more',
  ),
  PlayStyleAttribute(
    'betting.slow_play',
    'Slow playing',
    'always bets its very strong hands',
    'often checks or just calls a very strong hand on the flop and turn to trap',
  ),
  PlayStyleAttribute(
    'bluffing.bluff',
    'Bluffing',
    'never bets a weak hand',
    'often bets a weak hand when only one or two players are left',
  ),
  PlayStyleAttribute(
    'bluffing.semi_bluff',
    'Semi-bluffing',
    'only bets a middling hand for value',
    'often bets or raises a middling hand that still has cards to come',
  ),
  PlayStyleAttribute(
    'defense.bluff_catching',
    'Calling bluffs',
    'folds middling hands to a bet',
    'calls bets with middling hands to catch bluffs, most of all on the river',
  ),
  PlayStyleAttribute(
    'risk.risk_tolerance',
    'Risk taking',
    'avoids putting much of its stack at risk',
    'happy to put its whole stack in on a good chance',
  ),
  PlayStyleAttribute(
    'mood.unpredictability',
    'Unpredictability',
    'plays the same spot the same way every time',
    'varies its play a lot from hand to hand',
  ),
];

/// Category names for the `.conf` file and the editor, in order.
const playStyleCategories = <String, String>{
  'hands': 'Hand selection',
  'betting': 'Betting',
  'bluffing': 'Bluffing',
  'defense': 'Defense',
  'risk': 'Risk',
  'mood': 'Consistency',
};

/// A computer player's play style: a name and a value from 0 to 1 for each
/// of [playStyleAttributes]. Missing attributes are 0.5 (neutral).
class PlayStyle {
  /// Short id, the `[style id]` section in the `.conf` file.
  final String id;
  final String name;
  final String description;
  final Map<String, double> _values;

  PlayStyle(
    this.id, {
    String? name,
    this.description = '',
    Map<String, double> values = const {},
  }) : name = name ?? id,
       _values = {
         for (final a in playStyleAttributes)
           a.key: _clamp(values[a.key] ?? 0.5),
       };

  /// Every attribute at 0.5: a plain, sensible player.
  static final neutral = PlayStyle(
    'neutral',
    name: 'Neutral',
    description: 'Every attribute at its sensible default.',
  );

  static double _clamp(double v) => v.isNaN ? 0.5 : v.clamp(0.0, 1.0);

  double operator [](String key) {
    final v = _values[key];
    if (v == null) throw ArgumentError('Unknown play style attribute "$key"');
    return v;
  }

  Map<String, double> get values => Map.unmodifiable(_values);

  double get tightness => this['hands.tightness'];
  double get aggression => this['betting.aggression'];
  double get betSize => this['betting.bet_size'];
  double get slowPlay => this['betting.slow_play'];
  double get bluff => this['bluffing.bluff'];
  double get semiBluff => this['bluffing.semi_bluff'];
  double get bluffCatching => this['defense.bluff_catching'];
  double get riskTolerance => this['risk.risk_tolerance'];
  double get unpredictability => this['mood.unpredictability'];

  /// A copy with some attributes (or the name) changed.
  PlayStyle copyWith({
    String? id,
    String? name,
    String? description,
    Map<String, double> values = const {},
  }) => PlayStyle(
    id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    values: {..._values, ...values},
  );

  /// Plain JSON, so a style can be saved or sent over the network.
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    if (description.isNotEmpty) 'description': description,
    'values': _values,
  };

  factory PlayStyle.fromJson(Map<String, Object?> j) => PlayStyle(
    j['id'] as String? ?? 'custom',
    name: j['name'] as String?,
    description: j['description'] as String? ?? '',
    values: {
      for (final e in ((j['values'] as Map?) ?? const {}).entries)
        if (e.value is num) '${e.key}': (e.value as num).toDouble(),
    },
  );

  @override
  bool operator ==(Object other) =>
      other is PlayStyle &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      playStyleAttributes.every((a) => other[a.key] == this[a.key]);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    Object.hashAll([for (final a in playStyleAttributes) this[a.key]]),
  );

  @override
  String toString() => 'PlayStyle($id)';
}

/// The play styles a server or app uses, and which computer seat gets which.
class PlayStyleBook {
  /// Styles by id, in the order the file lists them.
  final Map<String, PlayStyle> styles;

  /// Style ids in the order computer seats take them: seat 1 gets the
  /// first, seat 2 the second, and so on, wrapping around. Seat 0 (usually
  /// the host) gets the last.
  final List<String> rotation;

  /// Problems found while reading the file, with line numbers. The book
  /// still works: bad lines are skipped and bad values are clamped.
  final List<String> warnings;

  PlayStyleBook(this.styles, {List<String>? rotation, this.warnings = const []})
    : rotation = List.unmodifiable(
        (rotation ?? styles.keys).where(styles.containsKey),
      ) {
    if (styles.isEmpty) throw ArgumentError('A play style book needs a style');
  }

  /// The styles that ship with Folding Table ([defaultPlayStylesConf]).
  static final PlayStyleBook builtIn = PlayStyleBook.parse(
    defaultPlayStylesConf,
  );

  List<String> get _order => rotation.isEmpty ? styles.keys.toList() : rotation;

  /// The style for a computer player in [seat]. The same seat always gets
  /// the same style, so a computer player keeps its style all game.
  PlayStyle forSeat(int seat) {
    final order = _order;
    return styles[order[(seat - 1) % order.length]]!;
  }

  /// Reads a `.conf` file. Never throws: anything it can't use becomes a
  /// warning, and a file with no usable style gives the built-in styles.
  static PlayStyleBook parse(String text) {
    final warnings = <String>[];
    final sections =
        <({String id, int line, Map<String, (String, int)> keys})>[];
    Map<String, (String, int)>? table;
    Map<String, (String, int)>? current;
    final lines = text.split(RegExp(r'\r?\n'));
    for (var i = 0; i < lines.length; i++) {
      final n = i + 1;
      final line = lines[i].trim();
      if (line.isEmpty || line.startsWith('#') || line.startsWith(';')) {
        continue;
      }
      if (line.startsWith('[')) {
        final m = RegExp(
          r'^\[\s*([A-Za-z]+)(?:\s+([A-Za-z0-9_-]+))?\s*\]$',
        ).firstMatch(line);
        if (m == null) {
          warnings.add('Line $n: could not read section "$line".');
          current = null;
          continue;
        }
        final kind = m[1]!.toLowerCase();
        if (kind == 'table' && m[2] == null) {
          current = table = {};
        } else if (kind == 'style' && m[2] != null) {
          final id = m[2]!.toLowerCase();
          if (sections.any((s) => s.id == id)) {
            warnings.add(
              'Line $n: style "$id" is listed twice; using the first.',
            );
            current = null;
          } else {
            current = {};
            sections.add((id: id, line: n, keys: current));
          }
        } else {
          warnings.add(
            'Line $n: unknown section "$line" (use [table] or [style name]).',
          );
          current = null;
        }
        continue;
      }
      final eq = line.indexOf('=');
      if (eq <= 0) {
        warnings.add('Line $n: expected "key = value".');
        continue;
      }
      if (current == null) {
        warnings.add('Line $n: "$line" is outside a section; skipped.');
        continue;
      }
      final key = line.substring(0, eq).trim().toLowerCase();
      var value = line.substring(eq + 1).trim();
      // Allow a comment after the value: "0.5  # neutral".
      final hash = value.indexOf(' #');
      if (hash >= 0) value = value.substring(0, hash).trim();
      current[key] = (value, n);
    }

    final known = {for (final a in playStyleAttributes) a.key};
    final styles = <String, PlayStyle>{};
    // Resolve styles in file order; based_on may only name an earlier style.
    for (final s in sections) {
      PlayStyle base = PlayStyle.neutral;
      final basedOn = s.keys['based_on'];
      if (basedOn != null) {
        final parent = styles[basedOn.$1.toLowerCase()];
        if (parent == null) {
          warnings.add(
            'Line ${basedOn.$2}: based_on "${basedOn.$1}" is not a style '
            'listed above this one.',
          );
        } else {
          base = parent;
        }
      }
      final values = <String, double>{};
      for (final e in s.keys.entries) {
        final (raw, n) = e.value;
        if (e.key == 'name' || e.key == 'description' || e.key == 'based_on') {
          continue;
        }
        if (!known.contains(e.key)) {
          warnings.add('Line $n: unknown attribute "${e.key}"; skipped.');
          continue;
        }
        final v = double.tryParse(raw);
        if (v == null || v.isNaN) {
          warnings.add('Line $n: "${e.key}" needs a number from 0 to 1.');
          continue;
        }
        if (v < 0 || v > 1) {
          warnings.add(
            'Line $n: "${e.key}" is $raw; using ${v.clamp(0, 1)} '
            '(values go from 0 to 1).',
          );
        }
        values[e.key] = v;
      }
      styles[s.id] = PlayStyle(
        s.id,
        name: s.keys['name']?.$1 ?? s.id,
        description: s.keys['description']?.$1 ?? '',
        values: {...base.values, ...values},
      );
    }

    List<String>? rotation;
    final t = table ?? const {};
    for (final e in t.entries) {
      if (e.key != 'rotation') {
        warnings.add('Line ${e.value.$2}: unknown table setting "${e.key}".');
      }
    }
    final r = t['rotation'];
    if (r != null) {
      rotation = [];
      for (final id in r.$1.split(',')) {
        final x = id.trim().toLowerCase();
        if (x.isEmpty) continue;
        if (styles.containsKey(x)) {
          rotation.add(x);
        } else {
          warnings.add('Line ${r.$2}: rotation names unknown style "$x".');
        }
      }
    }

    if (styles.isEmpty) {
      warnings.add('No usable styles found; using the built-in styles.');
      // Guard against a broken built-in file looping forever.
      if (identical(text, defaultPlayStylesConf)) {
        return PlayStyleBook({
          'neutral': PlayStyle.neutral,
        }, warnings: warnings);
      }
      final b = parse(defaultPlayStylesConf);
      return PlayStyleBook(b.styles, rotation: b.rotation, warnings: warnings);
    }
    return PlayStyleBook(styles, rotation: rotation, warnings: warnings);
  }

  /// Writes this book back out as a `.conf` file, with the attribute guide.
  String toConf() {
    final b = StringBuffer()..write(confHeader);
    b
      ..writeln('[table]')
      ..writeln('rotation = ${_order.join(', ')}');
    for (final s in styles.values) {
      b
        ..writeln()
        ..writeln('[style ${s.id}]')
        ..writeln('name = ${s.name}');
      if (s.description.isNotEmpty) b.writeln('description = ${s.description}');
      String? cat;
      for (final a in playStyleAttributes) {
        if (a.category != cat) {
          cat = a.category;
          b.writeln('# ${playStyleCategories[cat]}');
        }
        b.writeln('${a.key} = ${_fmt(s[a.key])}');
      }
    }
    return b.toString();
  }

  static String _fmt(double v) {
    final s = v.toStringAsFixed(2);
    return s.endsWith('0') ? v.toStringAsFixed(1) : s;
  }

  /// The comment block at the top of every play styles file.
  static String get confHeader {
    final b = StringBuffer()
      ..writeln(
        '# Folding Table: play styles for computer players in poker games.',
      )
      ..writeln('#')
      ..writeln(
        '# Each [style id] section is one play style. Every attribute is a',
      )
      ..writeln(
        '# number from 0 to 1, and 0.5 is the sensible default, so leave an',
      )
      ..writeln(
        '# attribute out to keep it at 0.5. Styles nudge how a computer player',
      )
      ..writeln(
        '# bets; every style still weighs its hand strength and the pot odds,',
      )
      ..writeln(
        "# so none of them plays foolishly. The game's Easy, Normal and Hard",
      )
      ..writeln(
        '# levels set how well a computer player reads its hand, on top of this.',
      )
      ..writeln('#')
      ..writeln('# Keys in a style section:')
      ..writeln('#   name         what players see')
      ..writeln('#   description  one line about the style')
      ..writeln('#   based_on     start from a style listed above this one')
      ..writeln('#')
      ..writeln('# Attributes, by category:');
    String? cat;
    for (final a in playStyleAttributes) {
      if (a.category != cat) {
        cat = a.category;
        b.writeln('#   ${playStyleCategories[cat]}');
      }
      b
        ..writeln('#     ${a.key}')
        ..writeln('#       0: ${a.low}')
        ..writeln('#       1: ${a.high}');
    }
    b
      ..writeln('#')
      ..writeln(
        '# [table] rotation lists the order computer seats take styles in:',
      )
      ..writeln('# seat 1 gets the first style, seat 2 the second, and so on,')
      ..writeln(
        '# wrapping around. Leave it out to use every style in file order.',
      )
      ..writeln('#')
      ..writeln(
        '# The server reads this file again when a game starts after it',
      )
      ..writeln(
        '# changes, so edits apply to new games without a restart. Problems',
      )
      ..writeln(
        '# are logged, and anything unreadable falls back to the defaults.',
      )
      ..writeln();
    return b.toString();
  }
}

/// The play styles that ship with Folding Table, as a `.conf` file. The
/// server writes this to `DATA_DIR/play-styles.conf` the first time it
/// starts, for administrators to edit.
final String defaultPlayStylesConf =
    '${PlayStyleBook.confHeader}'
    '''
[table]
rotation = shark, rock, calculator, maniac, fish, trapper, gambler

[style shark]
name = Shark
description = A strong regular: picky about hands, bets hard, bluffs when it makes sense.
hands.tightness = 0.6
betting.aggression = 0.75
betting.bet_size = 0.6
betting.slow_play = 0.3
bluffing.bluff = 0.35
bluffing.semi_bluff = 0.6
defense.bluff_catching = 0.55
risk.risk_tolerance = 0.55
mood.unpredictability = 0.4

[style rock]
name = Rock
description = Waits for big hands and rarely bluffs. When it bets, believe it.
hands.tightness = 0.85
betting.aggression = 0.35
betting.bet_size = 0.45
betting.slow_play = 0.2
bluffing.bluff = 0.05
bluffing.semi_bluff = 0.15
defense.bluff_catching = 0.25
risk.risk_tolerance = 0.2
mood.unpredictability = 0.15

[style calculator]
name = Calculator
description = Plays the odds and little else. The baseline the others lean away from.
hands.tightness = 0.55
betting.aggression = 0.5
betting.bet_size = 0.5
betting.slow_play = 0.25
bluffing.bluff = 0.15
bluffing.semi_bluff = 0.4
defense.bluff_catching = 0.5
risk.risk_tolerance = 0.5
mood.unpredictability = 0.1

[style maniac]
name = Maniac
description = Plays lots of hands, bets big and bluffs often.
hands.tightness = 0.2
betting.aggression = 0.9
betting.bet_size = 0.8
betting.slow_play = 0.1
bluffing.bluff = 0.55
bluffing.semi_bluff = 0.75
defense.bluff_catching = 0.6
risk.risk_tolerance = 0.85
mood.unpredictability = 0.7

[style fish]
name = Fish
description = Plays too many hands and calls too much, but seldom bets.
hands.tightness = 0.15
betting.aggression = 0.2
betting.bet_size = 0.35
betting.slow_play = 0.4
bluffing.bluff = 0.1
bluffing.semi_bluff = 0.15
defense.bluff_catching = 0.85
risk.risk_tolerance = 0.6
mood.unpredictability = 0.5

[style trapper]
name = Trapper
description = Checks its monsters and waits for others to bet into it.
based_on = calculator
betting.aggression = 0.4
betting.slow_play = 0.85
bluffing.bluff = 0.1
defense.bluff_catching = 0.6
mood.unpredictability = 0.3

[style gambler]
name = Gambler
description = Loves a big pot and will put its stack in on a decent chance.
based_on = calculator
hands.tightness = 0.35
betting.aggression = 0.65
betting.bet_size = 0.85
bluffing.bluff = 0.3
risk.risk_tolerance = 0.95
mood.unpredictability = 0.55
''';
