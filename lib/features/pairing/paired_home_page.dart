import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/components/handdrawn_card.dart';
import '../../design/components/couple_avatar.dart';
import '../../design/layouts/handdrawn_scaffold.dart';
import '../../design/theme/colors.dart';
import 'pairing_api.dart';
import 'pairing_credentials.dart';
import 'widgets/pairing_error_note.dart';
import 'widgets/recovery_code_note.dart';
import 'widgets/devices_card.dart';
import '../chat/chat_api.dart';
import '../home/room_view.dart';
import '../home/room_sync.dart';
import '../home/room_game.dart';
import '../home/memory_game.dart';
import '../../design/icons/home/home_icon.dart';
import '../../design/components/handdrawn_panel.dart';
import '../chat/chat_controller.dart';
import '../chat/chat_page.dart';
import 'pairing_recovery_page.dart';
import '../../l10n/generated/app_localizations.dart';

enum _Panel { chat, details, play }

class PairedHomePage extends StatefulWidget {
  const PairedHomePage({
    required this.credentials,
    required this.session,
    super.key,
    this.recoveryCodeToSave,
    this.storageWarning = false,
    this.chatApi,
    this.initialRoom,
  });

  final SavedPairingCredentials credentials;
  final PairingSession session;
  final String? recoveryCodeToSave;
  final bool storageWarning;
  final ChatApi? chatApi;
  final RoomSnapshot? initialRoom;

  @override
  State<PairedHomePage> createState() => _PairedHomePageState();
}

class _PairedHomePageState extends State<PairedHomePage>
    with WidgetsBindingObserver {
  late final ChatController _chat;
  final _profileApi = PairingApi();
  late PairingSession _profileSession;
  _Panel? _panel;
  final _focus = FocusNode();
  late final RoomGame _game;
  late final RoomSync _sync;
  int _lastUnread = 0;
  bool _loaded = false;
  bool _redirecting = false;
  bool _homeNotice = true;

  @override
  void initState() {
    super.initState();
    _game = RoomGame(
      inviter: widget.session.role == 'inviter',
      initial: widget.initialRoom,
    );
    _sync = RoomSync(
      widget.credentials,
      () => _game.snapshot,
      (position) => _game.partner = position,
      _revoke,
    );
    _sync.start();
    _profileSession = widget.session;
    if (widget.session.profile == null || widget.session.partner == null) {
      unawaited(_loadProfiles());
    }
    WidgetsBinding.instance.addObserver(this);
    _chat = ChatController(widget.chatApi ?? ChatApi(widget.credentials))
      ..setChatVisible(false)
      ..addListener(_changed);
    _chat.setForeground(
      WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );
    _chat.start();
  }

  /// Reads server-owned identities after invitation, recovery or device login.
  Future<void> _loadProfiles() async {
    try {
      final session = await _profileApi.validateSession(
        widget.credentials.serverURL,
        widget.credentials.accessToken,
      );
      if (mounted) setState(() => _profileSession = session);
    } on Object {
      // A profile lookup must not interrupt an otherwise usable chat session.
    }
  }

  /// Pauses polling and read receipts when the application leaves the foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    _sync.active = active;
    if (!active) {
      _game.stop();
      _sync.save();
    }
    _chat.setForeground(active);
  }

  void _revoke() {
    if (_redirecting || !mounted) return;
    _redirecting = true;
    _sync.invalidate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil<void>(
          MaterialPageRoute<void>(
            builder: (_) => PairingRecoveryPage(
              initialServerURL: widget.credentials.serverURL,
            ),
          ),
          (_) => false,
        );
      }
    });
    setState(() {});
  }

  /// Shows content-free unread reminders and redirects revoked device sessions.
  void _changed() {
    if (!mounted) return;
    if (_chat.unauthorized) {
      _revoke();
      return;
    }
    if (_loaded &&
        _chat.foreground &&
        _panel != _Panel.chat &&
        _chat.unreadCount > _lastUnread) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(
                context,
              )!.unreadFromPartner(_chat.unreadCount),
            ),
            action: SnackBarAction(
              label: AppLocalizations.of(context)!.openChat,
              onPressed: () => _show(_Panel.chat),
            ),
          ),
        );
    }
    _lastUnread = _chat.unreadCount;
    _loaded = _chat.loaded;
    setState(() {});
  }

  void _show(_Panel? panel) {
    FocusManager.instance.primaryFocus?.unfocus();
    _game.stop();
    _chat.setChatVisible(panel == _Panel.chat);
    setState(() {
      _panel = panel;
      if (panel == _Panel.details) _homeNotice = false;
    });
    if (panel == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _panel == null) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _sync.dispose();
    _profileApi.close();
    WidgetsBinding.instance.removeObserver(this);
    _chat.removeListener(_changed);
    _chat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final open = _panel != null;
    return PopScope(
      canPop: !open,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && open) _show(null);
      },
      child: HanddrawnScaffold(
        title: l10n.ourLittleHome,
        actions: open
            ? []
            : [
                Badge(
                  isLabelVisible: _chat.unreadCount > 0,
                  label: Text(
                    _chat.unreadCount > 99 ? '99+' : '${_chat.unreadCount}',
                  ),
                  child: HomeIconButton(
                    icon: HomeIcon.chat,
                    label: l10n.chat,
                    onPressed: () => _show(_Panel.chat),
                  ),
                ),
                HomeIconButton(
                  icon: HomeIcon.details,
                  label: l10n.home,
                  onPressed: () => _show(_Panel.details),
                ),
              ],
        body: SafeArea(
          child: Stack(
            children: [
              ExcludeFocus(
                excluding: open,
                child: Column(
                  children: [
                    ValueListenableBuilder(
                      valueListenable: _sync.offline,
                      builder: (_, offline, child) => offline
                          ? Text(l10n.roomOffline)
                          : const SizedBox.shrink(),
                    ),
                    if (_homeNotice &&
                        (widget.recoveryCodeToSave != null ||
                            widget.storageWarning))
                      MaterialBanner(
                        content: Text(
                          widget.storageWarning
                              ? l10n.loginNotSaved
                              : l10n.saveRecoveryCodeHome,
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => _show(_Panel.details),
                            child: Text(l10n.viewHome),
                          ),
                        ],
                      ),
                    Expanded(
                      child: RoomView(
                        game: _game,
                        focus: _focus,
                        play: () => _show(_Panel.play),
                      ),
                    ),
                  ],
                ),
              ),
              if (open)
                const ModalBarrier(
                  dismissible: false,
                  color: Color(0x443C3530),
                ),
              HanddrawnPanel(
                visible: open,
                title: switch (_panel) {
                  _Panel.details => l10n.home,
                  _Panel.play => l10n.memoryGame,
                  _ => l10n.ourConversation,
                },
                closeLabel: l10n.roomClose,
                onClose: () => _show(null),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Visibility(
                      visible: _panel == _Panel.chat,
                      maintainState: true,
                      child: ChatPage(
                        controller: _chat,
                        active: _panel == _Panel.chat,
                      ),
                    ),
                    if (_panel == _Panel.play) const MemoryGame(),
                    if (_panel == _Panel.details)
                      _HomeDetails(
                        credentials: widget.credentials,
                        session: _profileSession,
                        recoveryCodeToSave: widget.recoveryCodeToSave,
                        storageWarning: widget.storageWarning,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keeps pairing details, device management and recovery notes in the home panel.
class _HomeDetails extends StatelessWidget {
  const _HomeDetails({
    required this.credentials,
    required this.session,
    this.recoveryCodeToSave,
    this.storageWarning = false,
  });

  final SavedPairingCredentials credentials;
  final PairingSession session;
  final String? recoveryCodeToSave;
  final bool storageWarning;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          HanddrawnCard(
            color: const Color(0xFFF4F0FF),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (session.profile != null || session.partner != null) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (session.profile case final profile?)
                        Expanded(
                          child: CoupleAvatar(
                            avatar: profile.avatar,
                            nickname: profile.nickname,
                            label: l10n.yourProfile,
                          ),
                        ),
                      const SizedBox(width: 16),
                      if (session.partner case final partner?)
                        Expanded(
                          child: CoupleAvatar(
                            avatar: partner.avatar,
                            nickname: partner.nickname,
                            label: l10n.partnerProfile,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                const Icon(
                  Icons.home_rounded,
                  size: 36,
                  color: PawmateColors.rose,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.youAreHome,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: PawmateColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.connectedAsRole(session.role),
                  style: const TextStyle(
                    color: PawmateColors.softBrown,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.privateServer,
                  style: TextStyle(
                    color: PawmateColors.softBrown,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  credentials.serverURL,
                  style: const TextStyle(
                    color: PawmateColors.ink,
                    fontFamily: 'monospace',
                  ),
                ),
                if (session.pairID != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    l10n.homeId(session.pairID!),
                    style: const TextStyle(
                      color: PawmateColors.softBrown,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (storageWarning) ...[
            const SizedBox(height: 18),
            PairingErrorNote(
              message: recoveryCodeToSave != null
                  ? l10n.storageWarningRecovery
                  : l10n.storageWarningDevice,
            ),
          ],
          if (recoveryCodeToSave != null) ...[
            const SizedBox(height: 18),
            RecoveryCodeNote(recoveryCode: recoveryCodeToSave!),
          ],
          const SizedBox(height: 18),
          DevicesCard(credentials: credentials),
        ],
      ),
    );
  }
}
