import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ridewise/services/local_account_service.dart';
import 'package:ridewise/services/account_repository.dart';
import 'package:ridewise/widgets/home/discover_communities_view.dart';

void main() {
  testWidgets('DiscoverCommunitiesView renders topics, community cards, search, and join toggle',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final accountService = LocalAccountService();
    await accountService.createCommunity(
      name: 'ManilaCyclists',
      description: 'The premier community for cyclists navigating Metro Manila streets.',
      type: 'Public',
      isMature: false,
      topics: ['Cycling & Fits', 'Places & Travel'],
    );
    await accountService.createCommunity(
      name: 'FixieRiders',
      description: 'hephep hoorayyyh hephep hoorayyyy',
      type: 'Public',
      isMature: false,
      topics: ['Cycling & Fits', 'Sports'],
    );
    await accountService.createCommunity(
      name: 'twicememes',
      description: 'Twice memes and community discussion.',
      type: 'Public',
      isMature: false,
      topics: ['Internet Culture', 'Pop Culture'],
    );

    await tester.pumpWidget(
      Provider<AccountRepository>.value(
        value: accountService,
        child: const MaterialApp(
          home: Scaffold(
            body: DiscoverCommunitiesView(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Header & Topics
    expect(find.text('Discover communities'), findsOneWidget);
    expect(find.text('Explore communities by topic'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Cycling & Fits'), findsOneWidget);

    // Initial community cards
    expect(find.text('c/ManilaCyclists'), findsOneWidget);
    expect(find.text('c/FixieRiders'), findsOneWidget);

    // Search filter
    final searchField = find.byType(TextField);
    await tester.enterText(searchField, 'twicememes');
    await tester.pumpAndSettle();

    expect(find.text('c/twicememes'), findsOneWidget);
    expect(find.text('c/ManilaCyclists'), findsNothing);

    // Toggle Join
    final joinBtn = find.widgetWithText(OutlinedButton, 'Joined ✓').first;
    await tester.tap(joinBtn);
    await tester.pumpAndSettle();

    expect(find.text('Join'), findsOneWidget);
  });
}
