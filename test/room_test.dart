import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flame/game.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pawmate/features/home/room_game.dart';
import 'package:pawmate/features/home/room_sync.dart';
import 'package:pawmate/features/home/room_view.dart';
import 'package:pawmate/features/pairing/pairing_credentials.dart';
import 'package:pawmate/features/pairing/pairing_session_gate.dart';
import 'package:pawmate/l10n/generated/app_localizations.dart';

const user = SavedPairingCredentials(
  serverURL: 'https://home.example.test',
  accessToken: 'device',
  recoveryCode: '',
  pairID: 'home',
  role: 'inviter',
);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'movement respects the table and walls, and stops beside the partner',
    () {
      final game = RoomGame(
        inviter: true,
        initial: const RoomSnapshot(Offset(3, 6), Offset(7, 6)),
      );
      void move(Offset target) {
        game.target = target;
        for (int i = 0; i < 180; i++) {
          game.update(1 / 60);
        }
      }

      move(const Offset(3, 1));
      expect(game.me.dy, inInclusiveRange(4.55, 4.65));
      move(const Offset(3, 12));
      expect(game.me.dy, inInclusiveRange(7.6, 7.7));
      move(const Offset(7, 6));
      expect(game.near.value, isTrue);
      expect((game.me - game.partner).distance, greaterThan(.65));
    },
  );

  testWidgets(
    'offline restart restores both positions and permits local play',
    (tester) async {
      final store = PairingCredentials();
      await store.save(
        serverURL: user.serverURL,
        accessToken: user.accessToken,
        recoveryCode: '',
        pairID: user.pairID,
        role: user.role,
      );
      await store.saveRoom(user, {
        'me': [5, 6],
        'partner': [7, 6],
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PairingSessionGate(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final game = tester.widget<RoomView>(find.byType(RoomView)).game;
        expect(game.me, const Offset(5, 6));
        expect(game.partner, const Offset(7, 6));
        final origin =
            tester.getTopLeft(find.byType(GameWidget<RoomGame>)) + game.origin;
        await tester.tapAt(
          origin + RoomGame.project(const Offset(6, 6)) * game.zoom,
        );
        for (int i = 0; i < 25; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.pump();
        await tester.tap(find.text('Play matching pairs'));
        await tester.pump();
        expect(find.text('Hidden card 1'), findsOneWidget);
        await tester.tap(find.text('Hidden card 1'));
        await tester.pump();
        expect(find.text('Hidden card 1'), findsNothing);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect((await RoomSnapshot.read(user))!.me.dx, closeTo(6, .05));
      }, () => MockClient((_) async => throw http.ClientException('offline')));
    },
  );

  testWidgets(
    'reconnect publishes offline moves and preserves last received position',
    (tester) async {
      var me = const Offset(4, 6);
      var partner = const Offset(8, 6);
      var connected = true;
      final sent = <dynamic>[];
      final sync = RoomSync(
        user,
        () => RoomSnapshot(me, partner),
        (p) => partner = p,
        () => fail('unexpected revocation'),
        client: MockClient((request) async {
          if (!connected) throw http.ClientException('offline');
          sent.add(jsonDecode(request.body)['position']);
          return http.Response('{"partner":{"x":6,"y":5}}', 200);
        }),
      );
      await sync.start();
      await tester.pump();
      connected = false;
      me = const Offset(5, 6);
      await tester.pump(const Duration(seconds: 1));
      expect(sync.offline.value, isTrue);
      expect(partner, const Offset(6, 5));
      connected = true;
      await tester.pump(const Duration(seconds: 1));
      expect(sent.whereType<Map>().last, {'x': 5, 'y': 6});
      expect(sync.offline.value, isFalse);
      sync.dispose();
    },
  );
}
