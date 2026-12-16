/// The state machine for one hand (deal) of Gin Rummy.
library;

import 'dart:math';

import 'card.dart';
import 'melds.dart';
import 'rules.dart';

enum HandPhase {
  /// Start of the hand: the current player may take the upcard or pass.
  upcardOffer,

  /// The current player must draw from the stock or the discard pile.
  draw,

  /// The current player must discard, knock, or declare gin.
  discard,

  /// The hand is over; see [GinHand.result].
  finished,
}

enum HandEnding { knock, gin, bigGin, undercut, deadHand }

/// Thrown when a player tries a move the rules do not allow.
class IllegalMoveError extends StateError {
  IllegalMoveError(super.message);
}

/// How a hand ended and who scored.
class HandResult {
  final HandEnding ending;

  /// The player who knocked or went gin (null for a dead hand).
  final int? knocker;

  /// The player who scored (null for a dead hand).
  final int? winner;

  /// Points scored by [winner], already doubled for an Oklahoma spade.
  final int points;

  /// Best arrangement of each player's final hand. For the defender this is
  /// after lay-offs.
  final List<HandAnalysis> analyses;

  /// Cards the defender laid off on the knocker's melds.
  final List<Layoff> layoffs;

  /// The knocker's melds after lay-offs.
  final List<Meld> knockerMelds;

  const HandResult({
    required this.ending,
    required this.knocker,
    required this.winner,
    required this.points,
    required this.analyses,
    this.layoffs = const [],
    this.knockerMelds = const [],
  });

  int? get defender => knocker == null ? null : 1 - knocker!;

  @override
  String toString() => 'HandResult($ending, winner: $winner, points: $points)';
}

/// One hand of two-player Gin Rummy, from the deal to the final score.
///
/// Players are numbered 0 and 1. Moves are made by calling the action
/// methods; each one checks it is legal and throws [IllegalMoveError] if not.
class GinHand {
  final GameRules rules;
  final int dealer;

  final List<List<Card>> _hands;
  final List<Card> _stock;
  final List<Card> _discards;

  int _current;
  HandPhase _phase = HandPhase.upcardOffer;
  int _upcardPasses = 0;
  bool _mustDrawFromStock = false;
  Card? _pickedFromDiscard;
  HandResult? _result;

  /// Knock limit for this hand (Oklahoma may lower it).
  final int knockLimit;

  /// Score multiplier for this hand (2 for an Oklahoma spade upcard).
  final int multiplier;

  /// Cards each player has been seen taking from the discard pile.
  final List<List<Card>> pickedUpBy = [[], []];

  /// Every card each player has discarded this hand, in order (including
  /// cards the other player later picked up).
  final List<List<Card>> discardedBy = [[], []];

  /// Number of draws made so far this hand.
  int get turnsTaken => _turns;
  int _turns = 0;

  GinHand._(
    this.rules,
    this.dealer,
    this._hands,
    this._stock,
    this._discards,
    this.knockLimit,
    this.multiplier,
  ) : _current = 1 - dealer;

  /// Deals a new hand. [dealer] gets 10 cards, the other player 10, and one
  /// card is turned up to start the discard pile.
  factory GinHand.deal({
    required GameRules rules,
    required int dealer,
    Random? random,
    List<Card>? deck,
  }) {
    final cards = deck != null ? List.of(deck) : (fullDeck()..shuffle(random));
    if (cards.length != 52 || cards.toSet().length != 52) {
      throw ArgumentError('Deck must contain 52 distinct cards');
    }
    final hands = <List<Card>>[[], []];
    // Deal alternately, starting with the non-dealer.
    var p = 1 - dealer;
    for (var i = 0; i < 20; i++) {
      hands[p].add(cards.removeLast());
      p = 1 - p;
    }
    final upcard = cards.removeLast();
    var limit = rules.straightGin ? 0 : rules.knockLimit;
    var mult = 1;
    if (rules.oklahoma) {
      limit = upcard.rank == 1 ? 0 : upcard.value;
      if (upcard.suit == Suit.spades) mult = 2;
    }
    return GinHand._(rules, dealer, hands, cards, [upcard], limit, mult);
  }

  // ---- Read-only state ----

  HandPhase get phase => _phase;
  int get currentPlayer => _current;
  bool get isFinished => _phase == HandPhase.finished;
  HandResult? get result => _result;

  List<Card> hand(int player) => List.unmodifiable(_hands[player]);
  int get stockCount => _stock.length;
  List<Card> get discardPile => List.unmodifiable(_discards);
  Card? get topDiscard => _discards.isEmpty ? null : _discards.last;

  /// True when the current player can draw from the discard pile.
  bool get canDrawDiscard =>
      _phase == HandPhase.draw && !_mustDrawFromStock && _discards.isNotEmpty;

  bool get canDrawStock =>
      _phase == HandPhase.draw && _stock.length > rules.deadHandStockSize;

  /// Cards the current player may legally discard.
  List<Card> legalDiscards() {
    if (_phase != HandPhase.discard) return const [];
    return _hands[_current]
        .where(
          (c) => !(rules.noImmediateDiscardOfPickup && c == _pickedFromDiscard),
        )
        .toList();
  }

  /// Deadwood the current player would have after discarding [card].
  int deadwoodAfterDiscard(Card card) =>
      deadwoodValue(_hands[_current].where((c) => c != card).toList(), rules);

  /// True if the current player may knock (or go gin) discarding [card].
  bool canKnockWith(Card card) =>
      _phase == HandPhase.discard &&
      legalDiscards().contains(card) &&
      deadwoodAfterDiscard(card) <= knockLimit;

  /// True if the current player holds Big Gin.
  bool get canDeclareBigGin =>
      rules.bigGinAllowed &&
      _phase == HandPhase.discard &&
      analyzeHand(_hands[_current], rules).isGin;

  // ---- Actions ----

  void _require(HandPhase phase, int player) {
    if (_phase != phase) {
      throw IllegalMoveError('Expected phase $phase but was $_phase');
    }
    if (player != _current) {
      throw IllegalMoveError('It is player $_current\'s turn');
    }
  }

  /// Takes the first upcard during the opening offer.
  void takeUpcard(int player) {
    _require(HandPhase.upcardOffer, player);
    _takeDiscard(player);
  }

  /// Declines the first upcard. After both players pass, the non-dealer
  /// must draw from the stock.
  void passUpcard(int player) {
    _require(HandPhase.upcardOffer, player);
    _upcardPasses++;
    _current = 1 - _current;
    if (_upcardPasses == 2) {
      _phase = HandPhase.draw;
      _mustDrawFromStock = true;
    }
  }

  void drawFromStock(int player) {
    _require(HandPhase.draw, player);
    if (!canDrawStock) throw IllegalMoveError('Stock is exhausted');
    final card = _stock.removeLast();
    _hands[player].add(card);
    _pickedFromDiscard = null;
    _mustDrawFromStock = false;
    _phase = HandPhase.discard;
    _turns++;
  }

  void drawFromDiscard(int player) {
    _require(HandPhase.draw, player);
    if (!canDrawDiscard) {
      throw IllegalMoveError('Cannot draw from the discard pile now');
    }
    _takeDiscard(player);
  }

  void _takeDiscard(int player) {
    final card = _discards.removeLast();
    _hands[player].add(card);
    pickedUpBy[player].add(card);
    _pickedFromDiscard = card;
    _mustDrawFromStock = false;
    _phase = HandPhase.discard;
    _turns++;
  }

  void _removeForDiscard(int player, Card card) {
    if (!_hands[player].contains(card)) {
      throw IllegalMoveError('$card is not in player $player\'s hand');
    }
    if (rules.noImmediateDiscardOfPickup && card == _pickedFromDiscard) {
      throw IllegalMoveError('Cannot discard the card just picked up');
    }
    _hands[player].remove(card);
    _discards.add(card);
    pickedUpBy[player].remove(card);
    discardedBy[player].add(card);
  }

  /// Discards [card] and passes the turn. Ends the hand as dead if the
  /// stock is down to the dead-hand size.
  void discard(int player, Card card) {
    _require(HandPhase.discard, player);
    _removeForDiscard(player, card);
    _pickedFromDiscard = null;
    if (_stock.length <= rules.deadHandStockSize) {
      _finish(
        HandResult(
          ending: HandEnding.deadHand,
          knocker: null,
          winner: null,
          points: 0,
          analyses: [
            analyzeHand(_hands[0], rules),
            analyzeHand(_hands[1], rules),
          ],
        ),
      );
      return;
    }
    _current = 1 - _current;
    _phase = HandPhase.draw;
  }

  /// Discards [card] face down and knocks. With no deadwood this is gin.
  void knock(int player, Card card) {
    _require(HandPhase.discard, player);
    if (!canKnockWith(card)) {
      throw IllegalMoveError(
        knockLimit == 0
            ? 'Only gin is allowed in this hand'
            : 'Deadwood must be $knockLimit or less to knock',
      );
    }
    _removeForDiscard(player, card);
    _score(player, bigGin: false);
  }

  /// Lays down all 11 cards as melds without discarding.
  void declareBigGin(int player) {
    _require(HandPhase.discard, player);
    if (!canDeclareBigGin) throw IllegalMoveError('Not a Big Gin hand');
    _score(player, bigGin: true);
  }

  void _score(int knocker, {required bool bigGin}) {
    final defender = 1 - knocker;
    final k = analyzeHand(_hands[knocker], rules);
    final gin = k.isGin;
    final d = resolveDefender(
      _hands[defender],
      k.melds,
      rules,
      allowLayoffs: rules.layoffsAllowed && !gin,
    );
    final dv = d.deadwoodValue;
    final kv = k.deadwoodValue;

    HandEnding ending;
    int winner;
    int points;
    if (bigGin) {
      ending = HandEnding.bigGin;
      winner = knocker;
      points = rules.bigGinBonus + dv;
    } else if (gin) {
      ending = HandEnding.gin;
      winner = knocker;
      points = rules.ginBonus + dv;
    } else if (dv <= kv) {
      ending = HandEnding.undercut;
      winner = defender;
      points = kv - dv + rules.undercutBonus;
    } else {
      ending = HandEnding.knock;
      winner = knocker;
      points = dv - kv;
    }
    final analyses = List<HandAnalysis>.filled(2, k);
    analyses[defender] = d.analysis;
    _finish(
      HandResult(
        ending: ending,
        knocker: knocker,
        winner: winner,
        points: points * multiplier,
        analyses: analyses,
        layoffs: d.layoffs,
        knockerMelds: d.extendedKnockerMelds,
      ),
    );
  }

  void _finish(HandResult r) {
    _result = r;
    _phase = HandPhase.finished;
  }
}
