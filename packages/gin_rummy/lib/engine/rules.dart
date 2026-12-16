/// Rule settings, including optional house rules.
library;

/// Who deals the next hand after a hand that was won.
enum DealerRotation {
  /// Players take turns dealing.
  alternate,

  /// The winner of the previous hand deals.
  winnerDeals,

  /// The loser of the previous hand deals.
  loserDeals,
}

/// All settings that change how a game plays or scores.
///
/// The default constructor gives standard Gin Rummy. Every other field is a
/// house rule the player can toggle when starting a new game.
class GameRules {
  /// Maximum deadwood allowed to knock. Standard is 10.
  final int knockLimit;

  /// Oklahoma Gin: the first upcard sets the knock limit (Ace means gin
  /// only), and the hand scores double if the upcard is a spade.
  final bool oklahoma;

  /// Straight Gin: knocking is not allowed, only gin ends a hand.
  final bool straightGin;

  /// Allow Big Gin: all 11 cards melded after drawing, with no discard.
  final bool bigGinAllowed;

  final int ginBonus;
  final int bigGinBonus;
  final int undercutBonus;

  /// Points needed to win the match.
  final int targetScore;

  /// Bonus for winning the match.
  final int gameBonus;

  /// Bonus per hand won, added at the end of the match ("box" or "line").
  final int boxBonus;

  /// Double the winner's total if the loser scored no points.
  final bool shutoutDoubles;

  /// Defender may lay off deadwood on the knocker's melds.
  final bool layoffsAllowed;

  /// Ace may also be high in runs (Q-K-A).
  final bool aceHighRuns;

  /// Runs may wrap around the corner (K-A-2).
  final bool roundTheCorner;

  /// A card taken from the discard pile cannot be discarded the same turn.
  final bool noImmediateDiscardOfPickup;

  /// The hand is void when this many cards remain in the stock and the
  /// player who drew discards without knocking.
  final int deadHandStockSize;

  final DealerRotation dealerRotation;

  const GameRules({
    this.knockLimit = 10,
    this.oklahoma = false,
    this.straightGin = false,
    this.bigGinAllowed = true,
    this.ginBonus = 25,
    this.bigGinBonus = 31,
    this.undercutBonus = 25,
    this.targetScore = 100,
    this.gameBonus = 100,
    this.boxBonus = 25,
    this.shutoutDoubles = true,
    this.layoffsAllowed = true,
    this.aceHighRuns = false,
    this.roundTheCorner = false,
    this.noImmediateDiscardOfPickup = true,
    this.deadHandStockSize = 2,
    this.dealerRotation = DealerRotation.alternate,
  }) : assert(knockLimit >= 0 && knockLimit <= 10),
       assert(deadHandStockSize >= 0);

  /// Standard rules.
  static const standard = GameRules();

  GameRules copyWith({
    int? knockLimit,
    bool? oklahoma,
    bool? straightGin,
    bool? bigGinAllowed,
    int? ginBonus,
    int? bigGinBonus,
    int? undercutBonus,
    int? targetScore,
    int? gameBonus,
    int? boxBonus,
    bool? shutoutDoubles,
    bool? layoffsAllowed,
    bool? aceHighRuns,
    bool? roundTheCorner,
    bool? noImmediateDiscardOfPickup,
    int? deadHandStockSize,
    DealerRotation? dealerRotation,
  }) => GameRules(
    knockLimit: knockLimit ?? this.knockLimit,
    oklahoma: oklahoma ?? this.oklahoma,
    straightGin: straightGin ?? this.straightGin,
    bigGinAllowed: bigGinAllowed ?? this.bigGinAllowed,
    ginBonus: ginBonus ?? this.ginBonus,
    bigGinBonus: bigGinBonus ?? this.bigGinBonus,
    undercutBonus: undercutBonus ?? this.undercutBonus,
    targetScore: targetScore ?? this.targetScore,
    gameBonus: gameBonus ?? this.gameBonus,
    boxBonus: boxBonus ?? this.boxBonus,
    shutoutDoubles: shutoutDoubles ?? this.shutoutDoubles,
    layoffsAllowed: layoffsAllowed ?? this.layoffsAllowed,
    aceHighRuns: aceHighRuns ?? this.aceHighRuns,
    roundTheCorner: roundTheCorner ?? this.roundTheCorner,
    noImmediateDiscardOfPickup:
        noImmediateDiscardOfPickup ?? this.noImmediateDiscardOfPickup,
    deadHandStockSize: deadHandStockSize ?? this.deadHandStockSize,
    dealerRotation: dealerRotation ?? this.dealerRotation,
  );

  Map<String, Object> toJson() => {
    'knockLimit': knockLimit,
    'oklahoma': oklahoma,
    'straightGin': straightGin,
    'bigGinAllowed': bigGinAllowed,
    'ginBonus': ginBonus,
    'bigGinBonus': bigGinBonus,
    'undercutBonus': undercutBonus,
    'targetScore': targetScore,
    'gameBonus': gameBonus,
    'boxBonus': boxBonus,
    'shutoutDoubles': shutoutDoubles,
    'layoffsAllowed': layoffsAllowed,
    'aceHighRuns': aceHighRuns,
    'roundTheCorner': roundTheCorner,
    'noImmediateDiscardOfPickup': noImmediateDiscardOfPickup,
    'deadHandStockSize': deadHandStockSize,
    'dealerRotation': dealerRotation.name,
  };

  factory GameRules.fromJson(Map<String, dynamic> j) {
    const d = GameRules.standard;
    return GameRules(
      knockLimit: j['knockLimit'] as int? ?? d.knockLimit,
      oklahoma: j['oklahoma'] as bool? ?? d.oklahoma,
      straightGin: j['straightGin'] as bool? ?? d.straightGin,
      bigGinAllowed: j['bigGinAllowed'] as bool? ?? d.bigGinAllowed,
      ginBonus: j['ginBonus'] as int? ?? d.ginBonus,
      bigGinBonus: j['bigGinBonus'] as int? ?? d.bigGinBonus,
      undercutBonus: j['undercutBonus'] as int? ?? d.undercutBonus,
      targetScore: j['targetScore'] as int? ?? d.targetScore,
      gameBonus: j['gameBonus'] as int? ?? d.gameBonus,
      boxBonus: j['boxBonus'] as int? ?? d.boxBonus,
      shutoutDoubles: j['shutoutDoubles'] as bool? ?? d.shutoutDoubles,
      layoffsAllowed: j['layoffsAllowed'] as bool? ?? d.layoffsAllowed,
      aceHighRuns: j['aceHighRuns'] as bool? ?? d.aceHighRuns,
      roundTheCorner: j['roundTheCorner'] as bool? ?? d.roundTheCorner,
      noImmediateDiscardOfPickup:
          j['noImmediateDiscardOfPickup'] as bool? ??
          d.noImmediateDiscardOfPickup,
      deadHandStockSize: j['deadHandStockSize'] as int? ?? d.deadHandStockSize,
      dealerRotation: DealerRotation.values.firstWhere(
        (r) => r.name == j['dealerRotation'],
        orElse: () => d.dealerRotation,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GameRules && other.toJson().toString() == toJson().toString();

  @override
  int get hashCode => toJson().toString().hashCode;
}
