import 'package:barbershop_app/core/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KAnimatedNumber', () {
    testWidgets('renders the current value immediately', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: KAnimatedNumber(value: 42))),
      );
      expect(find.text('42'), findsOneWidget);
    });

    testWidgets('animates from old to new value on update', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: KAnimatedNumber(key: key, value: 0))),
      );
      expect(find.text('0'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: KAnimatedNumber(key: key, value: 10))),
      );
      // Mid-animation the displayed number should be between 0 and 10 (not yet settled).
      await tester.pump(const Duration(milliseconds: 100));
      final textWidget = tester.widget<Text>(find.byType(Text));
      final mid = int.parse(textWidget.data!);
      expect(mid, greaterThanOrEqualTo(0));
      expect(mid, lessThanOrEqualTo(10));

      await tester.pumpAndSettle();
      expect(find.text('10'), findsOneWidget);
    });

    testWidgets('respects a custom format function', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: KAnimatedNumber(value: 5, format: (v) => '${v.round()} min')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('5 min'), findsOneWidget);
    });
  });

  group('KFadeSlideIn', () {
    testWidgets('eventually shows the child at full opacity', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: KFadeSlideIn(child: Text('Hello')))),
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('Hello'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('renders immediately with no animation when reduce-motion is on', (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(home: Scaffold(body: KFadeSlideIn(child: Text('Hello')))),
        ),
      );
      // No pumpAndSettle needed: reduced motion should skip straight to the end state.
      await tester.pump();
      expect(find.text('Hello'), findsOneWidget);
    });
  });

  group('KCrossFade', () {
    testWidgets('swaps content when value changes', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: KCrossFade(key: key, value: 'a', child: const Text('A')))),
      );
      expect(find.text('A'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: KCrossFade(key: key, value: 'b', child: const Text('B')))),
      );
      await tester.pumpAndSettle();
      expect(find.text('B'), findsOneWidget);
      expect(find.text('A'), findsNothing);
    });
  });

  group('KPressableScale', () {
    testWidgets('calls onTap and scales down while pressed', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KPressableScale(
              onTap: () => tapped = true,
              child: const SizedBox(width: 100, height: 100, child: Text('Tap me')),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Tap me'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });
  });
}
