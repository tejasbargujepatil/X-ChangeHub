import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/core/design_system/light.dart';
import 'package:xchangehub/screens/growth/studio_art.dart';

void main() {
  testWidgets(
    'glass dock removes blur for high contrast and keeps actions usable',
    (t) async {
      for (final contrast in [false, true]) {
        var tapped = false;
        await t.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(highContrast: contrast),
              child: Scaffold(
                body: AmbientLight(
                  child: GlassDock(
                    child: TextButton(
                      onPressed: () => tapped = true,
                      child: const Text('Explore'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(
          find.byType(BackdropFilter),
          contrast ? findsNothing : findsOneWidget,
        );
        await t.tap(find.text('Explore'));
        expect(tapped, true);
      }
    },
  );
  testWidgets('skills stay readable at large text on a narrow phone', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 700),
            textScaler: TextScaler.linear(1.8),
          ),
          child: Scaffold(
            body: ListView(
              padding: Grid8.page,
              children: [
                const StudioHero(
                  'MY PATH',
                  'Build a portfolio',
                  'Continue your next exercise',
                ),
                StudioGrid([
                  ('Interview practice', Icons.school, mint, () {}),
                  ('Mentorship', Icons.person, lilac, () {}),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    expect(
      t.getTopLeft(find.text('Mentorship')).dx,
      t.getTopLeft(find.text('Interview practice')).dx,
    );
  });
}
