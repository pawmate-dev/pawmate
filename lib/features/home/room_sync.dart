import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../pairing/pairing_api.dart';
import '../pairing/pairing_credentials.dart';

List<double> _coordinates(Offset point) => [point.dx, point.dy];

Offset? _point(dynamic data) {
  if (data case [num x, num y] when x > 0 && x < 10 && y > 0 && y < 8) {
    return Offset(x.toDouble(), y.toDouble());
  }
  return null;
}

/// A snapshot also records that this installation reached a paired home.
class RoomSnapshot {
  const RoomSnapshot(this.me, this.partner);
  final Offset me;
  final Offset partner;

  static Future<RoomSnapshot?> read(SavedPairingCredentials user) async {
    try {
      final data = await PairingCredentials().readRoom(user);
      final me = _point(data?['me']);
      final partner = _point(data?['partner']);
      if (me != null && partner != null) return RoomSnapshot(me, partner);
    } on Object {
      // Missing or unreadable snapshots require normal session validation.
    }
    return null;
  }
}

class RoomSync {
  RoomSync(
    this.user,
    this.position,
    this.receive,
    this.revoked, {
    http.Client? client,
  }) : _client = client ?? http.Client();
  final SavedPairingCredentials user;
  final RoomSnapshot Function() position;
  final ValueChanged<Offset> receive;
  final VoidCallback revoked;
  final offline = ValueNotifier(false);
  final http.Client _client;
  Timer? _timer;
  bool _busy = false;
  bool _closed = false;
  Offset? _published;
  RoomSnapshot? _saved;
  bool _saving = false;
  bool _revoked = false;

  void invalidate() {
    _revoked = true;
    active = false;
    _timer?.cancel();
    if (!_saving) unawaited(PairingCredentials().forgetRoom());
  }

  Future<void> start() async {
    final cached = await RoomSnapshot.read(user);
    if (_closed || _revoked) return;
    _saved = cached;
    // The cached position may have been reached while offline.
    if (cached != null) receive(cached.partner);
    _tick();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
  }

  bool active = true;
  void _tick() {
    if (!active || _closed) return;
    save();
    if (!_busy) unawaited(_exchange());
  }

  Future<void> _exchange() async {
    _busy = true;
    final me = position().me;
    try {
      final uri = PairingApi.resolveEndpoint(
        PairingApi.parseServerURL(user.serverURL),
        '/api/v1/room',
      );
      final response = await _client
          .post(
            uri,
            headers: {
              'authorization': 'Bearer ${user.accessToken}',
              'content-type': 'application/json',
            },
            body: jsonEncode({
              if (me != _published) 'position': {'x': me.dx, 'y': me.dy},
            }),
          )
          .timeout(const Duration(seconds: 4));
      if (_closed || _revoked) return;
      if (response.statusCode == 401) {
        _timer?.cancel();
        revoked();
        return;
      }
      if (response.statusCode != 200) throw const FormatException();
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['partner'] case {'x': num x, 'y': num y}) {
        final partner = _point([x, y]);
        if (partner != null) {
          receive(partner);
          save();
        }
      }
      _published = me;
      offline.value = false;
    } on Object {
      if (!_closed) offline.value = true;
    } finally {
      _busy = false;
    }
  }

  Future<void> save() async {
    if (_saving || _revoked) return;
    _saving = true;
    try {
      while (true) {
        final now = position();
        if (now.me == _saved?.me && now.partner == _saved?.partner) break;
        await PairingCredentials().saveRoom(user, {
          'me': _coordinates(now.me),
          'partner': _coordinates(now.partner),
        });
        if (_revoked) break;
        _saved = now;
      }
    } on Object {
      // Keep playing in memory and retry on the next tick.
    } finally {
      _saving = false;
      if (_revoked) await PairingCredentials().forgetRoom();
    }
  }

  void dispose() {
    _closed = true;
    _timer?.cancel();
    _client.close();
    offline.dispose();
    save();
  }
}
