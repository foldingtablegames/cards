import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

import 'trick.dart';

/// Contract Bridge for four players, scored Chicago style: a set of four
/// deals with vulnerability rotating (none, dealer's side, dealer's side,
/// both), using duplicate scoring for each deal.
///
/// The auction goes round from the dealer. A bid names a number of tricks
/// over six and a strain (♣ ♦ ♥ ♠ or no trump); each bid must outrank the
/// last. Players may also pass, double an opponent's bid, or redouble a
/// double. Three passes after a bid end the auction; four passes to start
/// and the hand is redealt. The first player on the winning side to name
/// the strain is declarer and plays their partner's hand (dummy) too.
class Bridge extends TrickGame with Partnerships {
  static const strains = ['C', 'D', 'H', 'S', 'N'];
  static const strainSymbols = ['♣', '♦', '♥', '♠', 'NT'];

  final int deals;
  final List<int> score = [0, 0];
  final List<List<int>> history = [];

  /// The auction so far: (seat, call) where call is P, X, XX or e.g. 3H, 1N.
  final List<(int, String)> auction = [];
  int? highBid;
  int? highBidder;
  int doubled = 0;
  int passes = 0;

  /// Level picked on the first tap of a two-step bid, or null.
  int? picking;

  int? declarer;
  int? contractLevel;
  int? contractStrain;

  Bridge(super.names, {super.random, this.deals = 4}) {
    if (names.length != 4) throw ArgumentError('Bridge needs 4 players');
    dealer = 0;
    deal();
  }

  @override
  String get gameId => 'bridge';

  @override
  int get handSize => 13;

  int? get dummy => declarer == null ? null : partnerOf(declarer!);

  static String bidName(int value) =>
      '${value ~/ 5 + 1}${strainSymbols[value % 5]}';

  static String callName(String call) => switch (call) {
    'P' => 'Pass',
    'X' => 'Double',
    'XX' => 'Redouble',
    _ =>
      '${call.substring(0, 1)}${strainSymbols[strains.indexOf(call.substring(1))]}',
  };

  /// Vulnerability of [team] on the current deal.
  bool vulnerable(int team) {
    final d = handNumber % 4;
    if (d == 0) return false;
    if (d == 3) return true;
    return team == teamOf(dealer);
  }

  @override
  void dealt(List<Card> rest) {
    auction.clear();
    highBid = highBidder = null;
    doubled = passes = 0;
    picking = null;
    declarer = contractLevel = contractStrain = null;
    bidder = dealer;
    addLog(
      'Deal ${handNumber + 1} of $deals: ${names[dealer]} deals. Vulnerable: ${_vulText()}.',
    );
  }

  String _vulText() {
    final a = vulnerable(0), b = vulnerable(1);
    if (a && b) return 'both sides';
    if (!a && !b) return 'neither side';
    return teamName(a ? 0 : 1);
  }

  bool _canDouble(int seat) =>
      highBid != null && doubled == 0 && teamOf(highBidder!) != teamOf(seat);
  bool _canRedouble(int seat) =>
      doubled == 1 && teamOf(highBidder!) == teamOf(seat);

  int get _minBid => highBid == null ? 0 : highBid! + 1;

  @override
  List<MoveOption> auctionMoves(int seat) {
    if (picking != null) {
      final l = picking!;
      return [
        for (var s = 0; s < 5; s++)
          if ((l - 1) * 5 + s >= _minBid)
            MoveOption(
              'bid:$l${strains[s]}',
              '$l${strainSymbols[s]}',
              group: 'bid',
            ),
        const MoveOption('back', 'Back', group: 'pass'),
      ];
    }
    return [
      const MoveOption('pass', 'Pass', group: 'pass'),
      if (_canDouble(seat)) const MoveOption('double', 'Double'),
      if (_canRedouble(seat)) const MoveOption('redouble', 'Redouble'),
      for (var l = _minBid ~/ 5 + 1; l <= 7; l++)
        MoveOption('level:$l', 'Bid $l…', group: 'bid'),
    ];
  }

  @override
  void playAuction(int seat, String id) {
    if (id.startsWith('level:')) {
      picking = int.parse(id.substring(6));
      return;
    }
    if (id == 'back') {
      picking = null;
      return;
    }
    picking = null;
    switch (id) {
      case 'pass':
        auction.add((seat, 'P'));
        passes++;
        if (highBid == null && passes == 4) {
          addLog('Passed out. ${names[dealer]} deals again.');
          deal();
          return;
        }
        if (highBid != null && passes == 3) {
          _endAuction();
          return;
        }
      case 'double':
        auction.add((seat, 'X'));
        doubled = 1;
        passes = 0;
        addLog('${names[seat]} doubles.');
      case 'redouble':
        auction.add((seat, 'XX'));
        doubled = 2;
        passes = 0;
        addLog('${names[seat]} redoubles.');
      default:
        final call = id.substring(4);
        final value =
            (int.parse(call.substring(0, 1)) - 1) * 5 +
            strains.indexOf(call.substring(1));
        auction.add((seat, call));
        highBid = value;
        highBidder = seat;
        doubled = 0;
        passes = 0;
    }
    bidder = (seat + 1) % 4;
  }

  void _endAuction() {
    contractLevel = highBid! ~/ 5 + 1;
    contractStrain = highBid! % 5;
    final side = teamOf(highBidder!);
    final strain = strains[contractStrain!];
    declarer = auction
        .firstWhere(
          (c) =>
              teamOf(c.$1) == side && c.$2.endsWith(strain) && c.$2.length == 2,
        )
        .$1;
    trump = contractStrain! < 4 ? Suit.values[contractStrain!] : null;
    addLog('${names[declarer!]} declares $contractName.');
    startPlay((declarer! + 1) % 4);
  }

  String get contractName => contractLevel == null
      ? ''
      : '$contractLevel${strainSymbols[contractStrain!]}${['', 'X', 'XX'][doubled]}';

  @override
  int controllerOf(int seat) => playing && seat == dummy ? declarer! : seat;

  bool get dummyShown => playing && (tricksPlayed > 0 || trickOrder.isNotEmpty);

  @override
  void handFinished() {
    final side = teamOf(declarer!);
    final taken = tricksWon[declarer!] + tricksWon[dummy!];
    final pts = contractScore(
      level: contractLevel!,
      strain: contractStrain!,
      doubled: doubled,
      vulnerable: vulnerable(side),
      tricks: taken,
    );
    final row = [0, 0];
    if (pts >= 0) {
      row[side] = pts;
    } else {
      row[1 - side] = -pts;
    }
    for (var t = 0; t < 2; t++) {
      score[t] += row[t];
    }
    history.add(row);
    final need = contractLevel! + 6;
    addLog(
      taken >= need
          ? '$contractName made${taken > need ? ' +${taken - need}' : ''}: ${teamName(side)} +$pts.'
          : '$contractName down ${need - taken}: ${teamName(1 - side)} +${-pts}.',
    );
    handNumber++;
    if (handNumber >= deals) {
      finished = true;
      final w = score[0] >= score[1] ? 0 : 1;
      addLog(
        score[0] == score[1]
            ? 'A tie at ${score[0]}!'
            : '${teamName(w)} win ${score[w]} to ${score[1 - w]}.',
      );
      return;
    }
    dealer = (dealer + 1) % 4;
    deal();
  }

  /// Duplicate score for the declaring side (negative if they went down).
  static int contractScore({
    required int level,
    required int strain,
    required int doubled,
    required bool vulnerable,
    required int tricks,
  }) {
    final need = level + 6;
    final mult = [1, 2, 4][doubled];
    if (tricks < need) {
      final down = need - tricks;
      if (doubled == 0) return -down * (vulnerable ? 100 : 50);
      int pen;
      if (vulnerable) {
        pen = 200 + 300 * (down - 1);
      } else {
        pen = [0, 100, 300, 500][min(down, 3)] + 300 * max(0, down - 3);
      }
      return -pen * (doubled == 2 ? 2 : 1);
    }
    final perTrick = strain < 2 ? 20 : 30;
    final trickPts = (level * perTrick + (strain == 4 ? 10 : 0)) * mult;
    var total = trickPts;
    total += trickPts >= 100 ? (vulnerable ? 500 : 300) : 50;
    if (level == 6) total += vulnerable ? 750 : 500;
    if (level == 7) total += vulnerable ? 1500 : 1000;
    if (doubled > 0) total += doubled == 1 ? 50 : 100;
    final over = tricks - need;
    if (doubled == 0) {
      total += over * perTrick;
    } else {
      total += over * (vulnerable ? 200 : 100) * (doubled == 2 ? 2 : 1);
    }
    return total;
  }

  @override
  List<num> get standings => [for (var s = 0; s < 4; s++) score[teamOf(s)]];

  @override
  String seatDetail(int seat) {
    final t = teamOf(seat);
    String role;
    if (declarer == null) {
      role = seat == dealer ? 'Dealer' : '';
    } else if (seat == declarer) {
      role = 'Declarer · Won ${tricksWon[seat] + tricksWon[dummy!]}';
    } else if (seat == dummy) {
      role = 'Dummy';
    } else {
      role = 'Defender · Won ${tricksWon[seat] + tricksWon[partnerOf(seat)!]}';
    }
    return '$role\nScore ${score[t]}${vulnerable(t) ? ' · Vul' : ''}';
  }

  @override
  String? seatAction(int seat) {
    if (declarer != null) return seat == declarer ? contractName : null;
    for (final c in auction.reversed) {
      if (c.$1 == seat) return callName(c.$2);
    }
    return null;
  }

  @override
  String statusFor(int seat) {
    if (finished) {
      if (score[0] == score[1]) return 'A tie!';
      final w = score[0] > score[1] ? 0 : 1;
      return seat >= 0 && teamOf(seat) == w
          ? 'You and ${names[partnerOf(seat)!]} win ${score[w]} to ${score[1 - w]}!'
          : '${teamName(w)} win.';
    }
    if (!playing) {
      final high = highBid == null
          ? 'No bids yet.'
          : 'High bid ${bidName(highBid!)}${['', ' doubled', ' redoubled'][doubled]} by ${names[highBidder!]}.';
      if (seat == bidder) {
        return picking != null
            ? 'Bid $picking of what? $high'
            : 'Your call. $high';
      }
      return 'Waiting for ${names[bidder!]}. $high';
    }
    final need = contractLevel! + 6;
    final c = '$contractName by ${names[declarer!]}';
    if (controllerOf(turn) == seat) {
      final whose = turn == seat ? '' : ' from dummy';
      final goal = teamOf(seat) == teamOf(declarer!)
          ? 'need $need tricks'
          : 'need ${14 - need} to set it';
      return '$c, $goal. ${led == null ? 'Lead$whose.' : 'Play$whose, following ${led!.suit.plural} if you can.'}';
    }
    return '$c. Waiting for ${names[controllerOf(turn)]}${turn == dummy ? ' (dummy)' : ''}.';
  }

  @override
  List<PileView> centerPiles(int seat) => [
    PileView(
      id: 'dummy',
      label: dummy == null ? 'Dummy' : 'Dummy (${names[dummy!]})',
      layout: PileLayout.fan,
      capacity: 13,
      owner: null,
      cards: [
        if (dummyShown)
          for (final c in displayOrder(dummy!)) CardSlot(c),
      ],
    ),
  ];

  @override
  List<List<String>> get scoreSheet => [
    ['Team', for (var h = 0; h < history.length; h++) 'D${h + 1}', 'Total'],
    for (var t = 0; t < 2; t++)
      [teamName(t), for (final h in history) '${h[t]}', '${score[t]}'],
  ];

  @override
  Map<String, Object?> extraFor(int seat) => {
    'auction': [
      for (final c in auction) [c.$1, c.$2],
    ],
    'picking': picking,
    'highBid': highBid,
  };
}

/// Bids a simple natural system (12+ points to open, 1NT with 15-17
/// balanced, raise with support, bid game with 26 between the two hands)
/// and plays cards like [TrickBot].
class BridgeBot extends TrickBot {
  const BridgeBot([super.level]);

  static int hcp(List<Card> hand) => hand.fold(
    0,
    (n, c) =>
        n +
        switch (c.rank) {
          1 => 4,
          13 => 3,
          12 => 2,
          11 => 1,
          _ => 0,
        },
  );

  @override
  String bid(TableView view, Random rng) {
    final target = _target(view, rng);
    final picking = view.extra['picking'] as int?;
    if (target == null) return picking != null ? 'back' : 'pass';
    final level = int.parse(target.substring(0, 1));
    if (picking == null) return 'level:$level';
    return picking == level ? 'bid:$target' : 'back';
  }

  /// The bid to make, like "4S", or null to pass.
  String? _target(TableView view, Random rng) {
    final me = view.you, partner = (me + 2) % 4;
    final hand = view.hand;
    final calls = [
      for (final c in view.extra['auction'] as List)
        (c[0] as int, c[1] as String),
    ];
    final high = view.extra['highBid'] as int?;
    final noise = level == BotLevel.easy ? rng.nextInt(5) - 2 : 0;
    final points = hcp(hand) + noise;
    final len = [
      for (final s in Suit.values) hand.where((c) => c.suit == s).length,
    ];
    final balanced =
        len.every((l) => l >= 2) && len.where((l) => l == 2).length <= 1;
    bool isBid(String c) => c.length == 2;
    final myBids = calls.where((c) => c.$1 == me && isBid(c.$2)).toList();
    final partnerBids = calls
        .where((c) => c.$1 == partner && isBid(c.$2))
        .toList();
    final oppBids = calls
        .where((c) => c.$1 % 2 != me % 2 && isBid(c.$2))
        .toList();
    if (myBids.length >= 2) return null;

    int longest() {
      var best = 3;
      for (var s = 2; s >= 0; s--) {
        if (len[s] > len[best] || (len[s] == len[best] && s >= 2)) best = s;
      }
      // Prefer the longer major, else the longest suit overall.
      return best;
    }

    String? atLowest(int strain, {int maxLevel = 4}) {
      final min = high == null ? 0 : high + 1;
      for (var l = 1; l <= maxLevel; l++) {
        if ((l - 1) * 5 + strain >= min) return '$l${Bridge.strains[strain]}';
      }
      return null;
    }

    String? at(int level, int strain) {
      final v = (level - 1) * 5 + strain;
      if (high != null && v <= high) return null;
      return '$level${Bridge.strains[strain]}';
    }

    if (myBids.isEmpty && partnerBids.isEmpty) {
      if (oppBids.isEmpty) {
        if (balanced && points >= 20 && points <= 21) return at(2, 4);
        if (balanced && points >= 15 && points <= 17) return at(1, 4);
        if (points >= 12) return atLowest(longest(), maxLevel: 1);
        return null;
      }
      final s = longest();
      if (points >= 10 && len[s] >= 5) return atLowest(s, maxLevel: 2);
      return null;
    }

    if (myBids.isEmpty) {
      // Responding to partner.
      if (points < 6) return null;
      final p = partnerBids.last.$2;
      final ps = Bridge.strains.indexOf(p.substring(1));
      if (ps == 4) {
        final major = len[3] >= 5 ? 3 : (len[2] >= 5 ? 2 : -1);
        if (major >= 0 && points >= 10) return at(4, major);
        if (points >= 10) return at(3, 4);
        if (points >= 8) return at(2, 4);
        return null;
      }
      final support = len[ps];
      final isMajor = ps >= 2;
      if (support >= (isMajor ? 3 : 4)) {
        final lvl = points <= 9 ? 2 : (points <= 12 ? 3 : (isMajor ? 4 : 5));
        return at(lvl, ps) ?? (lvl >= 3 ? atLowest(ps, maxLevel: lvl) : null);
      }
      if (points >= 13) return at(3, 4);
      if (points >= 10) return at(2, 4);
      final s = longest();
      if (len[s] >= 5) return atLowest(s, maxLevel: 2);
      return at(1, 4);
    }

    // Opener's rebid.
    if (partnerBids.isEmpty) return null;
    final mine = myBids.first.$2;
    final ms = Bridge.strains.indexOf(mine.substring(1));
    final p = partnerBids.last.$2;
    final pl = int.parse(p.substring(0, 1));
    final ps = Bridge.strains.indexOf(p.substring(1));
    final est = ps == ms
        ? [0, 0, 7, 11, 13, 13, 13, 13][pl]
        : (ps == 4 ? [0, 7, 11, 13, 13, 13, 13, 13][pl] : 9);
    final total = points + est;
    if (ps == ms && ms != 4) {
      if (total >= 26) return at(ms >= 2 ? 4 : 5, ms);
      return null;
    }
    if (ps == 4) {
      if (total >= 26) {
        if (ms < 4 && ms >= 2 && len[ms] >= 6) return at(4, ms);
        return at(3, 4);
      }
      return null;
    }
    if (len[ps] >= 4) {
      return total >= 26 ? at(ps >= 2 ? 4 : 5, ps) : atLowest(ps, maxLevel: 3);
    }
    if (balanced) return total >= 26 ? at(3, 4) : atLowest(4, maxLevel: 2);
    if (ms < 4 && len[ms] >= 6) return atLowest(ms, maxLevel: 3);
    return null;
  }
}
