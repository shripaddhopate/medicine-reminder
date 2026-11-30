import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_reminder/logic/dose_status.dart';
import 'package:medicine_reminder/models/reminder_time.dart';
import 'package:medicine_reminder/ui/theme.dart';
import 'package:medicine_reminder/ui/widgets/dose_card.dart';
import 'package:medicine_reminder/ui/widgets/progress_card.dart';

import 'test_helpers.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  final day = DateTime(2026, 11, 27);

  testWidgets('pending dose shows the big button and calls back', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(_wrap(DoseCard(
      dose: testDose(date: day, time: const ReminderTime(9, 0)),
      now: DateTime(2026, 11, 27, 9, 10),
      onTaken: () => tapped++,
    )));

    expect(find.text('PENDING'), findsOneWidget);
    expect(find.text('Test Med'), findsOneWidget);
    expect(find.text('9:00 AM'), findsOneWidget);
    expect(find.text('After food'), findsOneWidget);
    await tester.tap(find.text('I HAVE TAKEN IT ✓'));
    expect(tapped, 1);
  });

  testWidgets('busy card disables the button (no double taps)', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(_wrap(DoseCard(
      dose: testDose(date: day),
      now: DateTime(2026, 11, 27, 9, 10),
      busy: true,
      onTaken: () => tapped++,
    )));
    await tester.tap(find.text('I HAVE TAKEN IT ✓'));
    expect(tapped, 0);
  });

  testWidgets('taken dose shows time taken and undo', (tester) async {
    var undone = 0;
    await tester.pumpWidget(_wrap(DoseCard(
      dose: testDose(date: day, taken: true, takenAt: DateTime(2026, 11, 27, 9, 5)),
      now: DateTime(2026, 11, 27, 10),
      onTaken: () {},
      onUndo: () => undone++,
    )));
    expect(find.text('TAKEN'), findsOneWidget);
    expect(find.text('Taken at 9:05 AM'), findsOneWidget);
    expect(find.text('I HAVE TAKEN IT ✓'), findsNothing);
    await tester.tap(find.text('Undo'));
    expect(undone, 1);
  });

  testWidgets('upcoming dose hides the button until close to time', (tester) async {
    await tester.pumpWidget(_wrap(DoseCard(
      dose: testDose(date: day, time: const ReminderTime(21, 0)),
      now: DateTime(2026, 11, 27, 10),
      onTaken: () {},
    )));
    expect(find.text('UPCOMING'), findsOneWidget);
    expect(find.text('I HAVE TAKEN IT ✓'), findsNothing);
    expect(find.text('Reminder at 9:00 PM'), findsOneWidget);
  });

  testWidgets('missed dose is red and can still be recorded', (tester) async {
    await tester.pumpWidget(_wrap(DoseCard(
      dose: testDose(date: day, time: const ReminderTime(8, 0)),
      now: DateTime(2026, 11, 27, 11, 0),
      onTaken: () {},
    )));
    expect(find.text('MISSED'), findsOneWidget);
    expect(find.textContaining('Due 3 hours ago'), findsOneWidget);
    expect(find.text('I HAVE TAKEN IT ✓'), findsOneWidget);
  });

  testWidgets('progress card shows counts', (tester) async {
    await tester.pumpWidget(_wrap(const ProgressCard(
      progress: DayProgress(total: 3, taken: 1, missed: 1),
    )));
    expect(find.text('1 of 3 taken'), findsOneWidget);
    expect(find.text('2'), findsOneWidget); // left
    expect(find.text('1 medicine is overdue'), findsOneWidget);
  });

  testWidgets('progress card all done', (tester) async {
    await tester.pumpWidget(_wrap(const ProgressCard(
      progress: DayProgress(total: 2, taken: 2, missed: 0),
    )));
    expect(find.text('All done for today!'), findsOneWidget);
  });
}
