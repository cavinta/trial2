import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridewise/widgets/home/start_community_wizard.dart';

void main() {
  testWidgets('StartCommunityWizard step-by-step creation flow works correctly',
      (WidgetTester tester) async {
    CreatedCommunityData? createdData;
    bool cancelled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StartCommunityWizard(
            onCancel: () => cancelled = true,
            onCreated: (data) => createdData = data,
          ),
        ),
      ),
    );

    // Step 1: Topics ("What is your community about?")
    expect(find.text('What is your community about?'), findsOneWidget);
    expect(find.text('STEP 1 OF 3'), findsOneWidget);

    // Next button disabled initially
    final nextBtnFinder = find.widgetWithText(ElevatedButton, 'Next >');
    expect(tester.widget<ElevatedButton>(nextBtnFinder).onPressed, isNull);

    // Add a topic
    final topicField = find.byType(TextField).first;
    await tester.enterText(topicField, 'Fixie');
    await tester.pump();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    // Verify topic chip added and Next button enabled
    expect(find.text('# Fixie'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(nextBtnFinder).onPressed, isNotNull);

    // Click Next > to go to Step 2
    await tester.tap(nextBtnFinder);
    await tester.pumpAndSettle();

    // Step 2: Access ("Choose a community type")
    expect(find.text('Choose a community type'), findsOneWidget);
    expect(find.text('STEP 2 OF 3'), findsOneWidget);

    // Select Private and toggle Mature
    await tester.ensureVisible(find.text('Private'));
    await tester.tap(find.text('Private'));
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    // Click Next > to go to Step 3
    final step2NextBtn = find.widgetWithText(ElevatedButton, 'Next >');
    await tester.ensureVisible(step2NextBtn);
    await tester.tap(step2NextBtn);
    await tester.pumpAndSettle();

    // Step 3: Essentials ("Tell us about your community")
    expect(find.text('Tell us about your community'), findsOneWidget);
    expect(find.text('STEP 3 OF 3'), findsOneWidget);

    final createBtnFinder = find.widgetWithText(ElevatedButton, 'Create');
    expect(tester.widget<ElevatedButton>(createBtnFinder).onPressed, isNull);

    // Fill name & description
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'fixieriders');
    await tester.enterText(
      fields.at(1),
      'A friendly crew for fixie riders: share builds, routes, and weekend rides.',
    );
    await tester.pumpAndSettle();

    expect(tester.widget<ElevatedButton>(createBtnFinder).onPressed, isNotNull);

    // Click Create
    await tester.ensureVisible(createBtnFinder);
    await tester.tap(createBtnFinder);
    await tester.pumpAndSettle();

    expect(createdData, isNotNull);
    expect(createdData!.name, 'fixieriders');
    expect(createdData!.type, 'Private');
    expect(createdData!.isMature, isTrue);
    expect(createdData!.topics, ['Fixie']);
  });
}
