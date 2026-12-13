import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridewise/widgets/home/post_comments_view.dart';

void main() {
  testWidgets('PostCommentsView renders header, post details, nested comments, and input bar',
      (WidgetTester tester) async {
    bool backed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: PostCommentsView(
          postId: 'post_1',
          communityName: 'c/FixieRiders',
          author: 'u/spokesmith_dan',
          timeAgo: '2d',
          title: 'Best gear ratio for city riding with a few hills?',
          bodyText:
              'Currently on 48×16 and finding the climbs a little tough. Thinking of switching to 46×17.',
          initialUpvotes: 48,
          initialCommentsCount: 14,
          currentUserHandle: 'spokes_and_coffee',
          onBack: () => backed = true,
        ),
      ),
    );

    // Header bar & Post title
    expect(find.text('c/FixieRiders'), findsOneWidget);
    expect(find.text('Best gear ratio for city riding with a few hills?'), findsOneWidget);

    // Post action pills & Dynamic Comment Counter
    expect(find.text('48'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('8 comments'), findsOneWidget);

    // Compressed reply threads
    expect(find.text('1 more reply'), findsOneWidget);
    expect(find.text('2 more replies'), findsOneWidget);

    // Tap "1 more reply" to expand
    final oneMoreReply = find.text('1 more reply');
    await tester.ensureVisible(oneMoreReply);
    await tester.tap(oneMoreReply);
    await tester.pumpAndSettle();

    expect(find.text('Skid patches wear more evenly too.'), findsOneWidget);

    // Bottom input bar
    expect(find.text('Join the conversation'), findsOneWidget);

    // Type a new comment
    final inputField = find.byType(TextField);
    await tester.enterText(inputField, 'Great discussion!');
    await tester.pumpAndSettle();

    // Tap send icon
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    // Verify comment added with user handle instead of "you"
    expect(find.text('Great discussion!'), findsOneWidget);
    expect(find.text('spokes_and_coffee'), findsWidgets);
    expect(find.text('9 comments'), findsOneWidget);
  });

  testWidgets('Replying to a specific comment targets that comment and expands its thread',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PostCommentsView(
          postId: 'post_1',
          communityName: 'c/FixieRiders',
          author: 'u/spokesmith_dan',
          timeAgo: '2d',
          title: 'Best gear ratio for city riding with a few hills?',
          initialUpvotes: 48,
          initialCommentsCount: 14,
          currentUserHandle: 'spokes_and_coffee',
          onBack: () {},
        ),
      ),
    );

    // Tap Reply under first gearhead_maria comment
    final replyButtons = find.text('Reply');
    await tester.tap(replyButtons.first);
    await tester.pumpAndSettle();

    // Verify Replying to banner
    expect(find.text('Replying to @gearhead_maria'), findsOneWidget);

    // Type reply
    final inputField = find.byType(TextField);
    await tester.enterText(inputField, 'I agree 100%!');
    await tester.pumpAndSettle();

    // Tap send
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    // Verify reply added
    expect(find.text('I agree 100%!'), findsOneWidget);
  });
}
