import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridewise/widgets/home/create_post_view.dart';

void main() {
  testWidgets('CreatePostView renders header, title input, toolbar, and community selector',
      (WidgetTester tester) async {
    bool closed = false;
    Map<String, dynamic>? createdData;

    await tester.pumpWidget(
      MaterialApp(
        home: CreatePostView(
          onClose: () => closed = true,
          onPostCreated: (data) => createdData = data,
        ),
      ),
    );

    // Initial state: Public Feed selected, Title input present
    expect(find.text('Public Feed'), findsOneWidget);
    expect(find.text('Title'), findsOneWidget);
    expect(find.text('Post'), findsOneWidget);

    // Rules should be removed
    expect(find.text('Rules'), findsNothing);

    // Toolbar items (Link, Photo, Video, Poll)
    expect(find.text('Link'), findsOneWidget);
    expect(find.text('Photo'), findsOneWidget);
    expect(find.text('Video'), findsOneWidget);
    expect(find.text('Poll'), findsOneWidget);

    // Click community dropdown to open selector
    await tester.tap(find.text('Public Feed'));
    await tester.pumpAndSettle();

    expect(find.text('Where would you like to post?'), findsOneWidget);
    expect(find.text('c/FixieRiders'), findsOneWidget);

    // Select c/FixieRiders
    await tester.tap(find.text('c/FixieRiders'));
    await tester.pumpAndSettle();

    expect(find.text('c/FixieRiders'), findsOneWidget);

    // Type a title
    final titleField = find.byType(TextField).first;
    await tester.enterText(titleField, 'Testing new fixie setup');
    await tester.pumpAndSettle();

    // Tap Post
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();

    expect(createdData, isNotNull);
    expect(createdData!['title'], equals('Testing new fixie setup'));
    expect(createdData!['communityName'], equals('c/FixieRiders'));
  });

  testWidgets('Link and Poll sections have close buttons to clear/remove attachments',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CreatePostView(
          onClose: () {},
          onPostCreated: (_) {},
        ),
      ),
    );

    // Tap Link in toolbar
    await tester.tap(find.text('Link'));
    await tester.pumpAndSettle();

    expect(find.text('LINK'), findsOneWidget);

    // Tap close button on Link attachment box
    final linkCloseBtn = find.byIcon(Icons.close_rounded).first;
    await tester.tap(linkCloseBtn);
    await tester.pumpAndSettle();

    expect(find.text('LINK'), findsNothing);

    // Tap Poll in toolbar
    await tester.tap(find.text('Poll'));
    await tester.pumpAndSettle();

    expect(find.text('POLL OPTIONS'), findsOneWidget);

    // Tap close button on Poll options box
    final pollCloseBtn = find.byIcon(Icons.close_rounded).first;
    await tester.tap(pollCloseBtn);
    await tester.pumpAndSettle();

    expect(find.text('POLL OPTIONS'), findsNothing);
  });
}
