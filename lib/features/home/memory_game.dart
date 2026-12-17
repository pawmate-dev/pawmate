import 'package:flutter/material.dart';
import '../../design/components/handdrawn_button.dart';
import '../../design/theme/spacing.dart';
import '../../l10n/generated/app_localizations.dart';

class MemoryGame extends StatefulWidget {
  const MemoryGame({super.key});
  @override
  State<MemoryGame> createState() => _MemoryGameState();
}

class _MemoryGameState extends State<MemoryGame> {
  final cards = [0, 1, 2, 0, 1, 2]..shuffle();
  final matched = <int>{};
  int? first;
  int? second;
  void flip(int index) {
    setState(() {
      if (first == null || second != null) {
        first = index;
        second = null;
        return;
      }
      if (cards[first!] == cards[index]) {
        matched.add(cards[index]);
        first = null;
      } else {
        second = index;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final symbols = strings.memorySymbols.split(',');
    return SingleChildScrollView(
      child: Column(
        children: [
          if (matched.length == symbols.length) ...[
            Text(strings.memoryWon),
            HanddrawnButton(
              label: strings.playAgain,
              onPressed: () => setState(() {
                matched.clear();
                cards.shuffle();
              }),
            ),
          ],
          Wrap(
            alignment: WrapAlignment.center,
            spacing: PawmateSpace.small,
            runSpacing: PawmateSpace.small,
            children: [
              for (int i = 0; i < cards.length; i++)
                Builder(
                  builder: (_) {
                    final visible =
                        matched.contains(cards[i]) || first == i || second == i;
                    return SizedBox(
                      width: 130,
                      child: HanddrawnButton(
                        primary: !visible,
                        label: visible
                            ? symbols[cards[i]]
                            : '${strings.hiddenCard} ${i + 1}',
                        onPressed:
                            matched.contains(cards[i]) ||
                                first == i && second == null
                            ? null
                            : () => flip(i),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
