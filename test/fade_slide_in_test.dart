import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/theme/plant_motion.dart';

Widget _list() {
  return MaterialApp(
    home: Scaffold(
      body: ScrollAwareAnimate(
        builder: (context, animate) => ListView.builder(
          itemCount: 40,
          itemBuilder: (context, index) => FadeSlideIn(
            index: index,
            animate: animate,
            child: SizedBox(height: 80, child: Text('строка $index')),
          ),
        ),
      ),
    ),
  );
}

final _animatedRows = find.byWidgetPredicate(
  (widget) => widget is FadeSlideIn && widget.animate,
);

void main() {
  testWidgets('до прокрутки строки появляются с анимацией', (tester) async {
    await tester.pumpWidget(_list());
    await tester.pump();

    expect(_animatedRows, findsWidgets);
    expect(find.byType(Opacity), findsWidgets);
  });

  testWidgets('после прокрутки новые строки появляются без анимации', (tester) async {
    await tester.pumpWidget(_list());
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();

    expect(find.byType(FadeSlideIn), findsWidgets);
    expect(_animatedRows, findsNothing);
    expect(find.byType(Opacity), findsNothing);
    expect(find.text('строка 12'), findsOneWidget);
  });

  testWidgets('анимацию можно выключить флагом', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: FadeSlideIn(animate: false, child: Text('строка'))),
      ),
    );

    expect(find.byType(Opacity), findsNothing);
    expect(find.text('строка'), findsOneWidget);
  });
}
