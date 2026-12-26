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

  /// Variants of one game (the Solitaire games) share a family and a single
  /// tile in the lobby; only the family's own entry is [listed].
  final String? family;
  final bool listed;

  const GameInfo({
    required this.id,
    required this.name,
    required this.blurb,
    required this.minPlayers,
    required this.maxPlayers,
    int? defaultPlayers,
    this.status = GameStatus.planned,
    this.rating = RatingMode.individual,
    this.family,
    this.listed = true,
  }) : defaultPlayers = defaultPlayers ?? minPlayers;

  bool get multiplayer => maxPlayers > 1;
}

/// Every game Folding Table offers or plans to, in lobby order.
const gameCatalog = <GameInfo>[
  GameInfo(
    id: 'gin-rummy',
    name: 'Gin Rummy',
    blurb: 'Form melds, knock with 10 or less, go for gin.',
    minPlayers: 2,
    maxPlayers: 2,
    status: GameStatus.playable,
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
    id: 'blackjack',
    name: 'Blackjack',
    blurb: 'Beat the dealer to 21. Most chips after ten hands wins.',
    minPlayers: 1,
    maxPlayers: 7,
    defaultPlayers: 2,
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
    status: GameStatus.playable,
    rating: RatingMode.teams,
  ),
  GameInfo(
    id: 'bridge',
    name: 'Bridge',
    blurb: 'Contract bridge: bid, then make your contract with your partner.',
    minPlayers: 4,
    maxPlayers: 4,
    status: GameStatus.playable,
    rating: RatingMode.teams,
  ),
  GameInfo(
    id: 'euchre',
    name: 'Euchre',
    blurb: 'Pick trump, take three of five tricks with your partner.',
    minPlayers: 4,
    maxPlayers: 4,
    status: GameStatus.playable,
    rating: RatingMode.teams,
  ),
  GameInfo(
    id: 'oh-hell',
    name: 'Oh Hell',
    blurb: 'Bid exactly how many tricks you will take. Not one more.',
    minPlayers: 3,
    maxPlayers: 7,
    defaultPlayers: 4,
    status: GameStatus.playable,
  ),
  GameInfo(
    id: 'whist',
    name: 'Whist',
    blurb: 'The classic partnership trick game. Trump is turned up.',
    minPlayers: 4,
    maxPlayers: 4,
    status: GameStatus.playable,
    rating: RatingMode.teams,
  ),
  GameInfo(
    id: 'pinochle',
    name: 'Pinochle',
    blurb: 'Bid, meld and take counters with a partner. A lighter version.',
    minPlayers: 4,
    maxPlayers: 4,
    status: GameStatus.playable,
    rating: RatingMode.teams,
  ),
  GameInfo(
    id: 'canasta',
    name: 'Canasta',
    blurb: 'Build seven-card melds with a partner. Two decks, 2s wild.',
    minPlayers: 2,
    maxPlayers: 4,
    defaultPlayers: 4,
    status: GameStatus.playable,
    rating: RatingMode.teams,
  ),
  GameInfo(
    id: 'rummy',
    name: 'Rummy',
    blurb: 'Lay down sets and runs and be first to go out.',
    minPlayers: 2,
    maxPlayers: 6,
    defaultPlayers: 4,
    status: GameStatus.playable,
  ),
  GameInfo(
    id: 'rummy-500',
    name: 'Rummy 500',
    blurb: 'Dig into the discard pile, score what you meld, race to 500.',
    minPlayers: 2,
    maxPlayers: 6,
    defaultPlayers: 3,
    status: GameStatus.playable,
  ),
  GameInfo(
    id: 'kings-corner',
    name: 'Kings Corner',
    blurb: 'Build down in alternating colours. Kings take the corners.',
    minPlayers: 2,
    maxPlayers: 4,
    defaultPlayers: 3,
    status: GameStatus.playable,
  ),
  GameInfo(
    id: 'cribbage',
    name: 'Cribbage',
    blurb: 'Fifteens, pairs and runs, pegged to 121.',
    minPlayers: 2,
    maxPlayers: 4,
    status: GameStatus.playable,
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
    blurb: 'Klondike, FreeCell, Spider, Yukon, Pyramid and Golf.',
    minPlayers: 1,
    maxPlayers: 1,
    status: GameStatus.playable,
    rating: RatingMode.highScore,
  ),
  ...solitaireVariants,
];

/// The Solitaire games. Each has its own high-score table.
const solitaireVariants = <GameInfo>[
  GameInfo(
    id: 'klondike-1',
    name: 'Klondike (draw 1)',
    blurb:
        'The classic. Build up the foundations from Ace to King; turn one card at a time.',
    minPlayers: 1,
    maxPlayers: 1,
    status: GameStatus.playable,
    rating: RatingMode.highScore,
    family: 'solitaire',
    listed: false,
  ),
  GameInfo(
    id: 'klondike-3',
    name: 'Klondike (draw 3)',
    blurb: 'Klondike turning three cards at a time. Harder.',
    minPlayers: 1,
    maxPlayers: 1,
    status: GameStatus.playable,
    rating: RatingMode.highScore,
    family: 'solitaire',
    listed: false,
  ),
  GameInfo(
    id: 'freecell',
    name: 'FreeCell',
    blurb: 'Every card face up, four free cells. Almost every deal can be won.',
    minPlayers: 1,
    maxPlayers: 1,
    status: GameStatus.playable,
    rating: RatingMode.highScore,
    family: 'solitaire',
    listed: false,
  ),
  GameInfo(
    id: 'spider-1',
    name: 'Spider (1 suit)',
    blurb: 'Two decks of spades. Build King-to-Ace runs to clear them.',
    minPlayers: 1,
    maxPlayers: 1,
    status: GameStatus.playable,
    rating: RatingMode.highScore,
    family: 'solitaire',
    listed: false,
  ),
  GameInfo(
    id: 'spider-2',
    name: 'Spider (2 suits)',
    blurb: 'Spades and hearts. Runs must be one suit to clear.',
    minPlayers: 1,
    maxPlayers: 1,
    status: GameStatus.playable,
    rating: RatingMode.highScore,
    family: 'solitaire',
    listed: false,
  ),
  GameInfo(
    id: 'spider-4',
    name: 'Spider (4 suits)',
    blurb: 'All four suits. For experts.',
    minPlayers: 1,
    maxPlayers: 1,
    status: GameStatus.playable,
    rating: RatingMode.highScore,
    family: 'solitaire',
    listed: false,
  ),
  GameInfo(
    id: 'yukon',
    name: 'Yukon',
    blurb:
        'Klondike without a stock: every card is dealt, and any face-up card moves with the cards on top of it.',
    minPlayers: 1,
    maxPlayers: 1,
    status: GameStatus.playable,
    rating: RatingMode.highScore,
    family: 'solitaire',
    listed: false,
  ),
  GameInfo(
    id: 'pyramid',
    name: 'Pyramid',
    blurb:
        'Pair uncovered cards that add up to 13, and clear the pyramid. Kings go on their own.',
    minPlayers: 1,
    maxPlayers: 1,
    status: GameStatus.playable,
    rating: RatingMode.highScore,
    family: 'solitaire',
    listed: false,
  ),
  GameInfo(
    id: 'golf-solitaire',
    name: 'Golf',
    blurb:
        'Play column cards one higher or lower than the waste, and clear all seven columns.',
    minPlayers: 1,
    maxPlayers: 1,
    status: GameStatus.playable,
    rating: RatingMode.highScore,
    family: 'solitaire',
    listed: false,
  ),
];

GameInfo gameInfo(String id) => gameCatalog.firstWhere(
  (g) => g.id == id,
  orElse: () => throw ArgumentError('Unknown game "$id"'),
);
