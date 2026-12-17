import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flame_forge2d/flame_forge2d.dart' as physics;
import 'package:flutter/foundation.dart';

import '../../design/theme/colors.dart';
import 'room_sync.dart';

const _sofa = Rect.fromLTWH(1, 0.4, 3.6, 1.35);
const _table = Rect.fromLTWH(2, 3, 2.1, 1.25);
const _plant = Rect.fromLTWH(8.5, 0.6, 0.9, 0.9);
const _walls = [
  Rect.fromLTWH(-1, -1, 12, 1),
  Rect.fromLTWH(-1, 8, 12, 1),
  Rect.fromLTWH(-1, 0, 1, 8),
  Rect.fromLTWH(10, 0, 1, 8),
];

/// Physics uses floor coordinates. Only rendering and input use the projection.
class RoomGame extends Game {
  RoomGame({required this.inviter, RoomSnapshot? initial}) {
    const first = Offset(4.3, 6);
    const second = Offset(6.7, 5);
    final start = initial?.me ?? (inviter ? first : second);
    final other = initial?.partner ?? (inviter ? second : first);
    companion =
        world.createBody(
          physics.BodyDef(position: Vector2(other.dx, other.dy)),
        )..createFixture(
          physics.FixtureDef(physics.CircleShape()..radius = .38, friction: 0),
        );
    near.value = (start - other).distance < 1.85;
    for (final rect in [..._walls, _sofa, _table, _plant]) {
      final shape = physics.PolygonShape()
        ..setAsBoxXY(rect.width / 2, rect.height / 2);
      world
          .createBody(
            physics.BodyDef(position: Vector2(rect.center.dx, rect.center.dy)),
          )
          .createFixture(physics.FixtureDef(shape));
    }
    player =
        world.createBody(
          physics.BodyDef(
            type: physics.BodyType.dynamic,
            position: Vector2(start.dx, start.dy),
            fixedRotation: true,
          ),
        )..createFixture(
          physics.FixtureDef(
            physics.CircleShape()..radius = .34,
            density: 1,
            friction: 0,
          ),
        );
  }
  final bool inviter;
  final world = physics.World(Vector2.zero());
  late final physics.Body player;
  late final physics.Body companion;
  Offset get partner => Offset(companion.position.x, companion.position.y);
  set partner(Offset value) {
    if (value == partner) return;
    companion.setTransform(Vector2(value.dx, value.dy), 0);
    if (paused) resumeEngine();
  }

  final near = ValueNotifier(false);
  Offset? target;
  Offset direction = Offset.zero;
  Offset get me => Offset(player.position.x, player.position.y);
  RoomSnapshot get snapshot => RoomSnapshot(me, partner);
  double get zoom => math.min(size.x / 464, size.y / 368);
  Offset get origin => Offset(size.x / 2 - 24 * zoom, size.y / 2 - 82 * zoom);
  static Offset project(Offset p) =>
      Offset((p.dx - p.dy) * 24, (p.dx + p.dy) * 14);
  static Offset unproject(Offset p) =>
      Offset(p.dy / 28 + p.dx / 48, p.dy / 28 - p.dx / 48);

  void walkTo(Offset screen) {
    if (zoom <= 0) return;
    target = unproject((screen - origin) / zoom);
    if (paused) resumeEngine();
  }

  void stop() {
    target = null;
    direction = Offset.zero;
    player.linearVelocity = Vector2.zero();
  }

  @override
  Color backgroundColor() => PawmateColors.paper;

  @override
  void update(double dt) {
    final previous = me;
    final delta = target == null ? unproject(direction) : target! - me;
    final time = dt.clamp(0.0, .05);
    if (delta.distance > .025 && time > 0) {
      final speed = target == null ? 3.6 : math.min(3.6, delta.distance / time);
      player.linearVelocity = Vector2(delta.dx, delta.dy)
        ..scale(speed / delta.distance);
      world.stepDt(time);
    } else if (delta.distance <= .025) {
      target = null;
    }
    near.value = (me - partner).distance < 1.85;
    if (time > 0 &&
        direction == Offset.zero &&
        (target == null || (me - previous).distance < .0001)) {
      stop();
      pauseEngine();
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(zoom);
    final art = _RoomArt(canvas);
    art.floor();
    final layers = <({double depth, VoidCallback draw})>[
      for (final rect in [_sofa, _plant, _table])
        (
          depth: rect.center.dx + rect.center.dy,
          draw: () => art.furniture(rect),
        ),
      (
        depth: partner.dx + partner.dy,
        draw: () => art.pet(partner, !inviter, false),
      ),
      (depth: me.dx + me.dy, draw: () => art.pet(me, inviter, true)),
    ]..sort((a, b) => a.depth.compareTo(b.depth));
    for (final layer in layers) {
      layer.draw();
    }
    canvas.restore();
  }
}

class _RoomArt {
  _RoomArt(this.canvas);
  final Canvas canvas;
  static const ink = PawmateColors.ink;
  static const cream = PawmateColors.card;
  static const blush = PawmateColors.rosePaper;
  static const pink = PawmateColors.rose;
  static const green = PawmateColors.mint;
  static const wood = PawmateColors.softBrown;
  static final honey = Color.lerp(wood, cream, .65)!;
  final pen = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  void shape(Path path, Color color) {
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(path, pen);
  }

  void oval(double x, double y, double w, double h, Color color) {
    shape(
      Path()
        ..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h)),
      color,
    );
  }

  void line(Offset a, Offset b) => canvas.drawLine(a, b, pen);
  Offset point(double x, double y, [double h = 0]) =>
      RoomGame.project(Offset(x, y)) - Offset(0, h);
  void face(List<Offset> points, Color color) =>
      shape(Path()..addPolygon(points, true), color);
  void box(Rect r, double height, Color color, [double base = 0]) {
    final corners = [
      r.topLeft,
      r.topRight,
      r.bottomRight,
      r.bottomLeft,
    ].map(RoomGame.project).toList();
    final top = [for (final p in corners) p - Offset(0, height + base)];
    final low = [for (final p in corners) p - Offset(0, base)];
    for (final i in [1, 2]) {
      face([
        top[i],
        top[i + 1],
        low[i + 1],
        low[i],
      ], Color.lerp(color, wood, i == 1 ? .36 : .2)!);
    }
    face(top, color);
  }

  void floor() {
    box(const Rect.fromLTWH(0, 0, 10, 8), 12, PawmateColors.paper, -12);
    final seam = Paint()
      ..color = wood.withAlpha(86)
      ..strokeWidth = 1;
    for (int i = 1; i < 8; i++) {
      canvas.drawLine(point(0, i.toDouble()), point(10, i.toDouble()), seam);
    }
    for (int i = 0; i < 8; i++) {
      for (double x = i.isEven ? 1 : 3; x < 10; x += 4) {
        canvas.drawLine(point(x, i.toDouble()), point(x, i + 1.0), seam);
      }
    }
    box(const Rect.fromLTWH(-.24, -.24, 10.24, .24), 84, blush);
    box(const Rect.fromLTWH(-.24, 0, .24, 8), 84, cream);
    // Window and muntins on the left wall.
    {
      const x = 0.0;
      face([
        point(x, 2, 66),
        point(x, 5.6, 66),
        point(x, 5.6, 20),
        point(x, 2, 20),
      ], PawmateColors.sky);
      line(point(x, 3.8, 66), point(x, 3.8, 20));
      line(point(x, 2, 43), point(x, 5.6, 43));
    }
    box(const Rect.fromLTWH(0, 1.8, .32, 4), 5, honey, 16);
    face([
      point(5.8, 0, 65),
      point(7.4, 0, 65),
      point(7.4, 0, 25),
      point(5.8, 0, 25),
    ], cream);
    canvas.save();
    final frame = point(6.6, 0, 45);
    canvas.translate(frame.dx, frame.dy);
    shape(
      Path()
        ..moveTo(0, 10)
        ..cubicTo(-24, -14, -4, -15, 0, -6)
        ..cubicTo(9, -16, 20, 0, 0, 10),
      pink,
    );
    canvas.restore();
    box(const Rect.fromLTWH(1, 2.2, 4.6, 3), 1, green);
    box(const Rect.fromLTWH(1.25, 2.45, 4.1, 2.5), 1, PawmateColors.paper, 1);
  }

  void furniture(Rect r) {
    if (r == _sofa) {
      box(r, 18, pink);
      box(Rect.fromLTWH(r.left, r.top, r.width, .33), 42, pink);
      for (final x in [1.3, 2.8]) {
        box(Rect.fromLTWH(x, .75, 1.45, 1), 6, blush, 18);
      }
      for (final x in [1.0, 4.25]) {
        box(Rect.fromLTWH(x, .55, .35, 1.25), 30, pink);
      }
    } else if (r == _table) {
      for (final p in [r.bottomLeft, r.bottomRight, r.topRight]) {
        box(Rect.fromCenter(center: p, width: .18, height: .18), 18, honey);
      }
      box(r, 6, honey, 18);
      box(const Rect.fromLTWH(2.3, 3.2, .65, .8), 4, green, 24);
      final cup = point(3.5, 3.6, 30);
      oval(cup.dx, cup.dy, 13, 14, cream);
      oval(cup.dx, cup.dy - 4, 12, 6, wood);
    } else {
      box(r, 21, honey);
      final root = point(r.center.dx, r.center.dy, 21);
      for (int i = -2; i <= 2; i++) {
        final end = root + Offset(i * 9, -38 + i.abs() * 9);
        line(root, end);
        oval(end.dx, end.dy, 15, 22, green);
      }
    }
  }

  void pet(Offset position, bool cat, bool local) {
    final feet = RoomGame.project(position);
    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    canvas.drawOval(
      const Rect.fromLTWH(-19, -6, 38, 12),
      Paint()..color = wood.withAlpha(80),
    );
    for (final x in [-7.0, 7.0]) {
      oval(x, -4, 10, 9, cream);
    }
    oval(0, -15, 26, 24, cat ? pink : green);
    for (final side in [-1.0, 1.0]) {
      if (cat) {
        face([
          Offset(side * 17, -31),
          Offset(side * 15, -51),
          Offset(side * 3, -40),
        ], blush);
      } else {
        oval(side * 9, -46, 11, 27, cream);
      }
    }
    oval(0, -30, 38, 30, cat ? blush : cream);
    for (final side in [-1.0, 1.0]) {
      oval(side * 7, -31, 2, 3, ink);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(side * 11, -26), width: 6, height: 3),
        Paint()..color = pink,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(-3, -27)
        ..quadraticBezierTo(0, -23, 3, -27),
      pen,
    );
    if (local) {
      final y = cat ? -58.0 : -66.0;
      face([Offset(-6, y - 7), Offset(6, y - 7), Offset(0, y)], pink);
    }
    canvas.restore();
  }
}
