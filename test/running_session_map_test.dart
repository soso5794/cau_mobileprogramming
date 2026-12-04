import 'dart:convert';
import 'package:exercise_assist/running/running_session_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

class _Tiles extends TileProvider {
  @override
  ImageProvider getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    ),
  );
}

void main() {
  const initial = LatLng(37.5, 127);
  late LatLng? position;
  late double? heading;
  late bool northUp;
  late StateSetter update;
  Future<MapController> open(WidgetTester tester) async {
    position = initial;
    heading = 90;
    northUp = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return RunningSessionMap(
                position: position,
                heading: heading,
                northUp: northUp,
                onToggleOrientation: () => setState(() => northUp = !northUp),
                points: const [],
                live: true,
                locating: false,
                onLocate: () {},
                tileProvider: _Tiles(),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!;
  }

  testWidgets(
    'heading faces up, compass toggles north, turns cross north smoothly',
    (tester) async {
      final map = await open(tester);
      expect(map.camera.rotation, closeTo(270, .01));
      final centre = map.camera.latLngToScreenOffset(initial);
      final east = map.camera.latLngToScreenOffset(
        const LatLng(37.5, 127.0001),
      );
      expect(east.dy, lessThan(centre.dy));
      expect(east.dx, closeTo(centre.dx, .1));
      await tester.tap(find.byKey(const Key('running-compass')));
      await tester.pumpAndSettle();
      expect(northUp, isTrue);
      expect(map.camera.rotation % 360, closeTo(0, .01));
      update(() => heading = 270);
      await tester.pumpAndSettle();
      expect(map.camera.rotation % 360, closeTo(0, .01));
      await tester.tap(find.byKey(const Key('running-compass')));
      await tester.pumpAndSettle();
      expect(map.camera.rotation % 360, closeTo(90, .01));
      update(() => heading = 359);
      await tester.pumpAndSettle();
      expect(map.camera.rotation % 360, closeTo(1, .01));
      update(() => heading = 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final turn = (map.camera.rotation + 180) % 360 - 180;
      expect(turn.abs(), lessThanOrEqualTo(1.01));
      await tester.pumpAndSettle();
      expect(map.camera.rotation % 360, closeTo(359, .01));
    },
  );

  testWidgets(
    'returns to latest fix after five seconds, resets delay after more interaction',
    (tester) async {
      final map = await open(tester);
      final canvas = find.byKey(const Key('running-live-map'));
      await tester.timedDrag(
        canvas,
        const Offset(90, 40),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      final explored = map.camera.center;
      expect(explored, isNot(initial));
      update(() {
        position = const LatLng(37.5001, 127);
        heading = 180;
      });
      await tester.pumpAndSettle();
      expect(map.camera.center, explored);
      await tester.pump(const Duration(seconds: 4));
      expect(map.camera.center, explored);
      await tester.timedDrag(
        canvas,
        const Offset(40, 20),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      final second = map.camera.center;
      await tester.pump(const Duration(seconds: 4));
      expect(map.camera.center, second);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(map.camera.center, position);
      expect(map.camera.rotation % 360, closeTo(180, .01));
      update(() => position = const LatLng(37.5002, 127));
      await tester.pumpAndSettle();
      expect(map.camera.center, position);
    },
  );

  testWidgets(
    'manual recenter restores selected mode; dispose cancels return timer',
    (tester) async {
      final map = await open(tester);
      await tester.tap(find.byKey(const Key('running-compass')));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(FlutterMap), const Offset(80, 40));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('running-recenter')));
      await tester.pumpAndSettle();
      expect(map.camera.center, position);
      expect(map.camera.rotation % 360, closeTo(0, .01));
      await tester.drag(find.byType(FlutterMap), const Offset(80, 40));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'waits until pointer release; automatic return keeps north mode',
    (tester) async {
      final map = await open(tester);
      await tester.tap(find.byKey(const Key('running-compass')));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(FlutterMap)),
      );
      await gesture.moveBy(const Offset(100, 40));
      await tester.pump();
      final explored = map.camera.center;
      await tester.pump(const Duration(seconds: 6));
      expect(map.camera.center, explored);
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(map.camera.center, position);
      expect(map.camera.rotation % 360, closeTo(0, .01));
      update(() {
        position = null;
        heading = null;
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('running-location-dot')), findsNothing);
      await tester.drag(find.byType(FlutterMap), const Offset(100, 40));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
