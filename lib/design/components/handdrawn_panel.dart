import 'package:flutter/material.dart';
import '../icons/home/home_icon.dart';
import '../theme/spacing.dart';
import 'handdrawn_card.dart';

/// Keeps the panel mounted so temporary dismissal preserves edits and scroll.
class HanddrawnPanel extends StatelessWidget {
  const HanddrawnPanel({
    required this.visible,
    required this.title,
    required this.closeLabel,
    required this.onClose,
    required this.child,
    super.key,
  });
  final bool visible;
  final String title;
  final String closeLabel;
  final VoidCallback onClose;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final header = Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        HomeIconButton(
          icon: HomeIcon.close,
          label: closeLabel,
          onPressed: onClose,
        ),
      ],
    );
    return Visibility(
      visible: visible,
      maintainState: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(PawmateSpace.small),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: PawmateSpace.contentWidth,
              maxHeight: 800,
            ),
            child: HanddrawnCard(
              padding: const EdgeInsets.all(PawmateSpace.small),
              child: Column(
                children: [
                  header,
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
