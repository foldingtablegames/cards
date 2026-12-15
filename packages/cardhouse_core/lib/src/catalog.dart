/// How far along a game is on the platform.
enum GameStatus { playable, inDevelopment, planned }

/// How skill ratings work for a game.
enum RatingMode {
  /// Every player for themselves (rated with TrueSkill free-for-all).
  individual,

  /// Fixed partnerships (Spades, Bridge, Euchre, partnership Canasta).
  teams,

  /// Single-player: a high-score table instead of a rating.
  highScore,
}

/// Static facts about a game, shown in the lobby and used by the server.
class GameInfo {
  final String id;
  final String name;
  final String blurb;
  final int minPlayers;
  final int maxPlayers;
  final int defaultPlayers;
  final GameStatus status;
  final RatingMode rating;

  /// Gin Rummy runs its own app from the submodule rather than the shared
  /// table, until its engine is moved onto [CardGame].
  final bool external;

  const GameInfo({
    required this.id,
    required this.name,
    required this.blurb,
    required this.minPlayers,
    required this.maxPlayers,
    int? defaultPlayers,
    this.status = GameStatus.planned,
    this.rating = RatingMode.individual,
    this.external = false,
  }) : defaultPlayers = defaultPlayers ?? minPlayers;

  bool get multiplayer => maxPlayers > 1;
}

/// Every game Cardhouse offers or plans to, in lobby order.
const gameCatalog = <GameInfo>[
  GameInfo(
    id: 'gin-rummy',
    name: 'Gin Rummy',
    blurb: 'Form melds, knock with 10 or less, go for gin.',
    minPlayers: 2,
    maxPlayers: 2,
    status: GameStatus.playable,
    external: true,
  ),
  GameInfo(
    id: 'crazy-eights',
    name: 'Crazy Eights',
    blurb: 'Match the suit or rank. Eights are wild.',
    minPlayers: 2,
    maxPlayers: 7,
    defaultPlayers: 4,
    status: GameStatus.playable,
  ),
  GameInfo(
    id: 'texas-holdem',
    name: "Texas Hold'em",
    blurb: 'No-limit poker. Two hole cards, five on the board.',
    minPlayers: 2,
    maxPlayers: 9,
    defaultPlayers: 6,
    status: GameStatus.playable,
  ),
  GameInfo(
    id: 'hearts',
    name: 'Hearts',
    blurb: 'Avoid hearts and the Queen of Spades, or shoot the moon.',
    minPlayers: 4,
    maxPlayers: 4,
    status: GameStatus.playable,
  ),
  GameInfo(
    id: 'spades',
    name: 'Spades',
    blurb: 'Bid your tricks with a partner. Spades are always trump.',
    minPlayers: 4,
    maxPlayers: 4,
    rating: RatingMode.teams,
  ),
  GameInfo(
    id: 'bridge',
    name: 'Bridge',
    blurb: 'Contract bridge: bid, then make your contract with your partner.',
    minPlayers: 4,
    maxPlayers: 4,
    rating: RatingMode.teams,
  ),
  GameInfo(
    id: 'euchre',
    name: 'Euchre',
    blurb: 'Pick trump, take three of five tricks with your partner.',
    minPlayers: 4,
    maxPlayers: 4,
    rating: RatingMode.teams,
  ),
  GameInfo(
    id: 'canasta',
    name: 'Canasta',
    blurb: 'Build seven-card melds with a partner.',
    minPlayers: 2,
    maxPlayers: 4,
    defaultPlayers: 4,
    rating: RatingMode.teams,
  ),
  GameInfo(
    id: 'rummy',
    name: 'Rummy',
    blurb: 'Lay down sets and runs and be first to go out.',
    minPlayers: 2,
    maxPlayers: 6,
    defaultPlayers: 4,
  ),
  GameInfo(
    id: 'cribbage',
    name: 'Cribbage',
    blurb: 'Fifteens, pairs and runs, pegged to 121.',
    minPlayers: 2,
    maxPlayers: 4,
  ),
  GameInfo(
    id: 'old-maid',
    name: 'Old Maid',
    blurb: "Pair off your cards and don't get stuck with the Old Maid.",
    minPlayers: 2,
    maxPlayers: 6,
    defaultPlayers: 4,
    status: GameStatus.playable,
  ),
  GameInfo(
    id: 'go-fish',
    name: 'Go Fish',
    blurb: 'Ask for ranks, collect books of four.',
    minPlayers: 2,
    maxPlayers: 6,
    defaultPlayers: 4,
    status: GameStatus.playable,
  ),
  GameInfo(
    id: 'solitaire',
    name: 'Solitaire',
    blurb: 'Klondike, FreeCell, Spider and more.',
    minPlayers: 1,
    maxPlayers: 1,
    rating: RatingMode.highScore,
  ),
];

GameInfo gameInfo(String id) => gameCatalog.firstWhere(
  (g) => g.id == id,
  orElse: () => throw ArgumentError('Unknown game "$id"'),
);
