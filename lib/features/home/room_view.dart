import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../design/components/handdrawn_button.dart';
import '../../design/theme/spacing.dart';
import '../../l10n/generated/app_localizations.dart';
import 'room_game.dart';

class RoomView extends StatelessWidget {
  const RoomView({
    required this.game,
    required this.play,
    required this.focus,
    super.key,
  });
  final RoomGame game;
  final VoidCallback play;
  final FocusNode focus;

  KeyEventResult _move(FocusNode node, KeyEvent event) {
    final directions = {
      LogicalKeyboardKey.arrowLeft: Offset(-1, 0),
      LogicalKeyboardKey.arrowRight: Offset(1, 0),
      LogicalKeyboardKey.arrowDown: Offset(0, 1),
      LogicalKeyboardKey.arrowUp: Offset(0, -1),
    };
    if (!directions.containsKey(event.logicalKey)) {
      return KeyEventResult.ignored;
    }
    if (game.paused) game.resumeEngine();
    game.target = null;
    game.direction = HardwareKeyboard.instance.logicalKeysPressed.fold(
      Offset.zero,
      (sum, key) => sum + (directions[key] ?? Offset.zero),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return Focus(
      focusNode: focus,
      autofocus: true,
      onKeyEvent: _move,
      onFocusChange: (active) {
        if (!active) game.stop();
      },
      child: Column(
        children: [
          Expanded(
            child: Semantics(
              label: strings.roomMove,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (event) {
                  focus.requestFocus();
                  game.walkTo(event.localPosition);
                },
                onPanUpdate: (event) {
                  focus.requestFocus();
                  game.walkTo(event.localPosition);
                },
                child: IgnorePointer(
                  child: GameWidget(game: game, autofocus: false),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(PawmateSpace.large),
            child: ValueListenableBuilder(
              valueListenable: game.near,
              builder: (_, near, child) => ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320, minHeight: 52),
                child: near
                    ? HanddrawnButton(
                        label: strings.memoryGame,
                        onPressed: play,
                      )
                    : Center(
                        heightFactor: 1,
                        child: Text(
                          strings.roomMove,
                          textAlign: TextAlign.center,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
