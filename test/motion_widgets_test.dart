import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focuslock/shared/motion/motion.dart';

/// Finder for the [Offstage] owned by the [StaggeredEntrance]. Rooted at
/// the (always visible) entrance widget and with `skipOffstage: false` so
/// the target is still found while it sits under `Offstage(offstage: true)`.
Finder _entranceOffstage() => find.descendant(
      of: find.byType(StaggeredEntrance),
      matching: find.byType(Offstage),
      skipOffstage: false,
    );

void main() {
  testWidgets(
    'StaggeredEntrance completes its entrance and can be pumped to end',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: StaggeredEntrance(
            index: 0,
            child: SizedBox(key: ValueKey('target'), width: 10, height: 10),
          ),
        ),
      );

      // Before the entrance controller starts, the child is fully offstage.
      expect(
        tester.widget<Offstage>(_entranceOffstage()).offstage,
        isTrue,
      );

      // Advance past the entrance and any pending timers.
      await tester.pumpAndSettle();

      expect(
        tester.widget<Offstage>(_entranceOffstage()).offstage,
        isFalse,
      );
      expect(find.byKey(const ValueKey('target')), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const ValueKey('target'))).dy, 0.0);
    },
  );

  testWidgets('StaggeredEntrance delays later items in the stagger', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            StaggeredEntrance(
              index: 1,
              child: SizedBox(key: ValueKey('later'), width: 10, height: 10),
            ),
          ],
        ),
      ),
    );

    // Item with index 1 waits one interval (80ms) before starting.
    expect(
      tester.widget<Offstage>(_entranceOffstage()).offstage,
      isTrue,
    );
    await tester.pump(const Duration(milliseconds: 10));
    expect(
      tester.widget<Offstage>(_entranceOffstage()).offstage,
      isTrue,
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Offstage>(_entranceOffstage()).offstage,
      isFalse,
    );
  });

  testWidgets(
    'StaggeredEntrance renders visible immediately with animations disabled',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: StaggeredEntrance(
              index: 3,
              child: SizedBox(key: ValueKey('target'), width: 10, height: 10),
            ),
          ),
        ),
      );
      await tester.pump();

      // No stagger delay applies; the child is visible straight away.
      expect(
        tester.widget<Offstage>(_entranceOffstage()).offstage,
        isFalse,
      );
    },
  );

  testWidgets('BreathingGlow builds and pumps without errors', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: BreathingGlow(
          colors: [Color(0x1F10B981), Color(0x0010B981)],
          radius: 0.8,
        ),
      ),
    );
    // One full build frame plus a chunk of the 9s breath cycle; catches
    // asserts that only fire while animating.
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('BreathingGlow stays static with animations disabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: BreathingGlow(
            colors: [Color(0x1F10B981), Color(0x0010B981)],
            radius: 0.8,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('PressableScale fires a selection haptic on release', (
    tester,
  ) async {
    final hapticCalls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      hapticCalls.add(call);
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        home: PressableScale(
          onTap: () {},
          child:
              const SizedBox(key: ValueKey('target'), width: 20, height: 20),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('target'))),
    );
    await tester.pumpAndSettle();

    // Pressing must not fire the haptic: it fires on release, so a gesture
    // that turns into a scroll (cancelled before up) stays silent.
    expect(
      hapticCalls.where((c) => c.method == 'HapticFeedback.vibrate').length,
      0,
    );

    await gesture.up();
    await tester.pumpAndSettle();
    // HapticFeedback.selectionClick sends exactly one vibrate request on
    // release of a completed tap.
    expect(
      hapticCalls.where((c) => c.method == 'HapticFeedback.vibrate').length,
      1,
    );
  });

  testWidgets('PhaseSwitcher cross-fades when the phase changes', (
    tester,
  ) async {
    Widget page(String phase) => MaterialApp(
          home: Scaffold(
            body: Center(
              child: PhaseSwitcher(
                phase: phase,
                child: Text(
                  'label-$phase',
                  key: ValueKey(phase),
                ),
              ),
            ),
          ),
        );

    await tester.pumpWidget(page('focus'));
    await tester.pumpAndSettle();
    expect(find.text('label-focus'), findsOneWidget);

    await tester.pumpWidget(page('break'));
    // Mid-transition: both children coexist in the cross-fade stack.
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('label-focus'), findsOneWidget);
    expect(find.text('label-break'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('label-focus'), findsNothing);
    expect(find.text('label-break'), findsOneWidget);
  });

  testWidgets(
    'PhaseSwitcher swaps immediately with animations disabled',
    (tester) async {
      Widget page(String phase) => MaterialApp(
            home: Scaffold(
              body: Center(
                child: MediaQuery(
                  data: const MediaQueryData(disableAnimations: true),
                  child: PhaseSwitcher(
                    phase: phase,
                    child: Text('label-$phase'),
                  ),
                ),
              ),
            ),
          );

      await tester.pumpWidget(page('focus'));
      await tester.pump();

      await tester.pumpWidget(page('break'));
      await tester.pump();

      expect(find.text('label-focus'), findsNothing);
      expect(find.text('label-break'), findsOneWidget);
    },
  );

  testWidgets(
    'PhaseSwitcher does not restart the transition on child rebuilds',
    (tester) async {
      // Same phase but different child content (e.g. a ticking countdown):
      // no second walk-in should occur.
      Widget page(int seconds) => MaterialApp(
            home: Scaffold(
              body: Center(
                child: PhaseSwitcher(
                  phase: 'focus',
                  child: Text('tick-$seconds'),
                ),
              ),
            ),
          );

      await tester.pumpWidget(page(59));
      await tester.pumpAndSettle();
      await tester.pumpWidget(page(58));
      await tester.pumpAndSettle();

      expect(find.text('tick-58'), findsOneWidget);
      expect(find.text('tick-59'), findsNothing);
    },
  );

  testWidgets('PressableScale scales down while held and restores on release',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: PressableScale(
          onTap: () => taps++,
          child: const SizedBox(key: ValueKey('target'), width: 20, height: 20),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('target'))),
    );
    await tester.pumpAndSettle(); // Let the press-forward animation land.

    ScaleTransition scaleTransition =
        tester.widget<ScaleTransition>(find.byType(ScaleTransition));
    expect(scaleTransition.scale.value, lessThan(1.0));

    await gesture.up();
    await tester.pumpAndSettle();

    scaleTransition = tester.widget<ScaleTransition>(find.byType(ScaleTransition));
    expect(scaleTransition.scale.value, closeTo(1.0, 0.001));
    expect(taps, 1);
  });
}
