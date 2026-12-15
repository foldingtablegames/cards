import 'package:material_ui/material_ui.dart' hide Card;

import 'engine/engine.dart';

void main() => runApp(const GinRummyApp());

class GinRummyApp extends StatelessWidget {
  const GinRummyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Gin Rummy',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.green.shade800),
          useMaterial3: true,
        ),
        home: const EnginePreview(),
      );
}

/// Temporary page that deals a hand with the rules engine and shows the best
/// melds. Replaced by the real game table in a later step.
class EnginePreview extends StatefulWidget {
  const EnginePreview({super.key});

  @override
  State<EnginePreview> createState() => _EnginePreviewState();
}

class _EnginePreviewState extends State<EnginePreview> {
  late GinHand _hand;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() => _hand = GinHand.deal(rules: GameRules.standard, dealer: 0);

  @override
  Widget build(BuildContext context) {
    final cards = _hand.hand(1).toList()..sort();
    final a = analyzeHand(cards, GameRules.standard);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Gin Rummy (in development)')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Rules engine preview', style: text.headlineSmall),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [for (final c in cards) _CardChip(c)],
              ),
              const SizedBox(height: 16),
              for (final m in a.melds)
                Text('${m.type.name}: ${m.cards.join(' ')}',
                    style: text.bodyLarge),
              Text('Deadwood: ${a.deadwood.join(' ')} = ${a.deadwoodValue}',
                  style: text.bodyLarge),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => setState(_deal),
                child: const Text('Deal again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardChip extends StatelessWidget {
  const _CardChip(this.card);
  final Card card;

  @override
  Widget build(BuildContext context) => Container(
        width: 48,
        height: 68,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.black26),
        ),
        child: Text(card.toString(),
            style: TextStyle(
                fontSize: 18,
                color: card.suit.isRed ? Colors.red.shade700 : Colors.black)),
      );
}
