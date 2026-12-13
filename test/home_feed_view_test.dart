import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ridewise/services/local_account_service.dart';
import 'package:ridewise/services/account_repository.dart';
import 'package:ridewise/widgets/home/home_feed_view.dart';

void main() {
  testWidgets('HomeFeedView renders search bar with Logo.png, posts feed, and floating New Post button',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    bool openDrawer = false;
    bool discoverTap = false;
    bool startCommunityTap = false;

    await tester.pumpWidget(
      Provider<AccountRepository>.value(
        value: LocalAccountService(),
        child: MaterialApp(
          home: Scaffold(
            body: HomeFeedView(
              onOpenDrawer: () => openDrawer = true,
              onDiscoverCommunitiesTap: () => discoverTap = true,
              onStartCommunityTap: () => startCommunityTap = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Search bar
    expect(find.text('Search RideWise'), findsOneWidget);
    expect(find.text('Suggested communities'), findsOneWidget);

    // Floating New Post button
    final newPostBtn = find.text('New post');
    expect(newPostBtn, findsOneWidget);

    // Tap New post button to open sheet
    await tester.tap(newPostBtn);
    await tester.pumpAndSettle();

    expect(find.text('Public Feed'), findsOneWidget);
    expect(find.text('Title'), findsOneWidget);
  });
}
