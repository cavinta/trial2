import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridewise/main.dart';
import 'package:ridewise/models/account_permissions.dart';
import 'package:ridewise/models/local_account.dart';
import 'package:ridewise/models/registration_data.dart';
import 'package:ridewise/screens/account_credentials_screen.dart';
import 'package:ridewise/screens/auth/sign_in_screen.dart';
import 'package:ridewise/screens/choose_account_screen.dart';
import 'package:ridewise/screens/home/landing_screen.dart';
import 'package:ridewise/screens/onboarding/face_verification_screen.dart';
import 'package:ridewise/screens/onboarding/id_selection_screen.dart';
import 'package:ridewise/screens/onboarding/next_onboarding_screen.dart';
import 'package:ridewise/screens/onboarding/professional_details_screen.dart';
import 'package:ridewise/screens/onboarding/professional_registration_screen.dart';
import 'package:ridewise/screens/onboarding/professional_submission_success_screen.dart';
import 'package:ridewise/screens/onboarding/registration_success_screen.dart';
import 'package:ridewise/screens/personal_info_screen.dart';
import 'package:ridewise/services/auth_service.dart';
import 'package:ridewise/services/local_account_service.dart';
import 'package:ridewise/services/password_hasher.dart';
import 'package:ridewise/services/registration_service.dart';
import 'package:ridewise/theme/app_colors.dart';
import 'package:ridewise/widgets/aspirant_illustration.dart';
import 'package:ridewise/widgets/cyclist_fitter_illustration.dart';
import 'package:ridewise/widgets/cyclist_illustration.dart';
import 'package:ridewise/widgets/fitter_illustration.dart';

RegistrationData _buildRegistrationData({
  required List<AccountRole> roles,
  required String username,
  required String email,
  String mobileNumber = '09171234567',
  String firstName = 'Alex',
  String lastName = 'Morgan',
}) {
  return RegistrationData()
    ..setRoles(roles)
    ..updatePersonalInfo(
      firstName: firstName,
      lastName: lastName,
      username: username,
      email: email,
      mobileNumber: mobileNumber,
      dateOfBirth: DateTime(1995, 5, 10),
      gender: 'Woman',
    )
    ..updateCredentials(
      password: 'RiderPass12!',
      confirmPassword: 'RiderPass12!',
      acceptedTerms: true,
    );
}

Future<void> _fillPersonalInfoAndContinue(
  WidgetTester tester, {
  required String firstName,
  required String lastName,
  required String username,
  required String email,
  String mobile = '09171234567',
  String gender = 'Woman',
}) async {
  final textFields = find.byType(TextField);
  await tester.enterText(textFields.at(0), firstName);
  await tester.enterText(textFields.at(1), lastName);
  await tester.enterText(textFields.at(2), username);
  await tester.enterText(textFields.at(3), email);
  await tester.enterText(textFields.at(4), mobile);
  await tester.tap(textFields.at(5));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Select Gender'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(gender).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continue'));
  await tester.pumpAndSettle();
}

Future<void> _fillCredentialsAndCreateAccount(
  WidgetTester tester, {
  String password = 'RiderPass12!',
}) async {
  final credFields = find.byType(TextField);
  await tester.enterText(credFields.at(0), password);
  await tester.enterText(credFields.at(1), password);
  await tester.tap(find.byKey(const Key('credentials_terms_checkbox')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Create Account'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'ChooseAccountScreen separates Aspirant and Cyclist/Fitter sections, shows disclaimer, and enforces mutual exclusivity + multi-select',
      (WidgetTester tester) async {
    final registrationData = RegistrationData();

    await tester.pumpWidget(
      MaterialApp(
        home: ChooseAccountScreen(
          registrationData: registrationData,
          onContinue: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify structural keys: Aspirant card, divider, multi-role hint, Cyclist and Fitter cards
    expect(find.byKey(const Key('role_card_aspirant')), findsOneWidget);
    expect(find.byKey(const Key('role_sections_divider')), findsOneWidget);
    expect(find.byKey(const Key('multi_role_hint')), findsOneWidget);
    expect(
      find.text('You can select both Cyclist and Bicycle Fitter.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('role_card_cyclist')), findsOneWidget);
    expect(find.byKey(const Key('role_card_fitter')), findsOneWidget);
    expect(find.byType(AspirantIllustration), findsOneWidget);
    expect(find.byType(CyclistIllustration), findsOneWidget);
    expect(find.byType(FitterIllustration), findsOneWidget);

    // Removed elements must not appear
    expect(find.byKey(const Key('role_section_getting_started')), findsNothing);
    expect(
      find.byKey(const Key('role_section_cycling_professional')),
      findsNothing,
    );
    expect(find.byKey(const Key('multi_role_disclaimer_card')), findsNothing);

    // Aspirant card is above the divider; Cyclist and Fitter cards are below
    final aspirantBox =
        tester.getRect(find.byKey(const Key('role_card_aspirant')));
    final dividerBox =
        tester.getRect(find.byKey(const Key('role_sections_divider')));
    final cyclistBox =
        tester.getRect(find.byKey(const Key('role_card_cyclist')));
    expect(aspirantBox.bottom, lessThan(dividerBox.top));
    expect(dividerBox.bottom, lessThan(cyclistBox.top));

    // 1. Select Cyclist only
    await tester.ensureVisible(find.byKey(const Key('role_card_cyclist')));
    await tester.tap(find.byKey(const Key('role_card_cyclist')));
    await tester.pumpAndSettle();
    expect(registrationData.roles, const [AccountRole.cyclist]);

    // 2. Select Bicycle Fitter simultaneously -> Cyclist + Bicycle Fitter
    await tester.ensureVisible(find.byKey(const Key('role_card_fitter')));
    await tester.tap(find.byKey(const Key('role_card_fitter')));
    await tester.pumpAndSettle();
    expect(
      registrationData.roles,
      const [AccountRole.cyclist, AccountRole.fitter],
    );
    expect(
      find.text("Selected: I'm a Cyclist and a Bicycle Fitter"),
      findsOneWidget,
    );

    // 3. Deselect Cyclist -> Bicycle Fitter only
    await tester.ensureVisible(find.byKey(const Key('role_card_cyclist')));
    await tester.tap(find.byKey(const Key('role_card_cyclist')));
    await tester.pumpAndSettle();
    expect(registrationData.roles, const [AccountRole.fitter]);

    // 4. Select both again, then select Aspirant -> clears Cyclist & Fitter
    await tester.ensureVisible(find.byKey(const Key('role_card_cyclist')));
    await tester.tap(find.byKey(const Key('role_card_cyclist')));
    await tester.pumpAndSettle();
    expect(registrationData.isMultiRole, isTrue);

    await tester.ensureVisible(find.byKey(const Key('role_card_aspirant')));
    await tester.tap(find.byKey(const Key('role_card_aspirant')));
    await tester.pumpAndSettle();
    expect(registrationData.roles, const [AccountRole.aspirant]);
    expect(registrationData.hasCyclistRole, isFalse);
    expect(registrationData.hasFitterRole, isFalse);

    // 5. Select Cyclist while Aspirant is active -> deselects Aspirant
    await tester.ensureVisible(find.byKey(const Key('role_card_cyclist')));
    await tester.tap(find.byKey(const Key('role_card_cyclist')));
    await tester.pumpAndSettle();
    expect(registrationData.roles, const [AccountRole.cyclist]);
    expect(registrationData.hasAspirantRole, isFalse);

    // 6. Select Aspirant, then select Fitter -> deselects Aspirant
    await tester.ensureVisible(find.byKey(const Key('role_card_aspirant')));
    await tester.tap(find.byKey(const Key('role_card_aspirant')));
    await tester.pumpAndSettle();
    expect(registrationData.hasAspirantRole, isTrue);

    await tester.ensureVisible(find.byKey(const Key('role_card_fitter')));
    await tester.tap(find.byKey(const Key('role_card_fitter')));
    await tester.pumpAndSettle();
    expect(registrationData.roles, const [AccountRole.fitter]);
    expect(registrationData.hasAspirantRole, isFalse);
  });

  testWidgets(
      'Aspirant registration reuses exact Cyclist screens/fields/steps, saves Aspirant role only, and opens Aspirant dashboard',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final localAccountService = LocalAccountService(
      store: store,
      passwordHasher: Pbkdf2PasswordHasher(iterations: 10000),
    );
    final registrationService =
        LocalRegistrationService(localAccountService: localAccountService);

    await tester.pumpWidget(
      RideWiseApp(
        localAccountService: localAccountService,
        registrationService: registrationService,
      ),
    );

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    // Select Aspirant
    await tester.ensureVisible(find.byKey(const Key('role_card_aspirant')));
    await tester.tap(find.byKey(const Key('role_card_aspirant')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Exact same PersonalInfoScreen & ID Scan availability as Cyclist
    expect(find.byType(PersonalInfoScreen), findsOneWidget);
    expect(find.text('Scan ID to Autofill Information'), findsOneWidget);
    expect(find.text('First name'), findsOneWidget);
    expect(find.text('Last name'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Mobile number'), findsOneWidget);
    expect(find.text('Date of birth'), findsOneWidget);
    expect(find.text('Gender'), findsOneWidget);

    // Verify ID scan flow is available identically
    await tester.tap(find.text('Scan ID to Autofill Information'));
    await tester.pumpAndSettle();
    expect(find.byType(IdSelectionScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await _fillPersonalInfoAndContinue(
      tester,
      firstName: 'Mia',
      lastName: 'Santos',
      username: 'miaspirant',
      email: 'mia.aspirant@ridewise.app',
    );

    // Exact same AccountCredentialsScreen
    expect(find.byType(AccountCredentialsScreen), findsOneWidget);
    await _fillCredentialsAndCreateAccount(tester, password: 'AspirantPass1!');

    // Exact same RegistrationSuccessScreen
    expect(find.byType(RegistrationSuccessScreen), findsOneWidget);
    expect(find.byType(AspirantIllustration), findsOneWidget);
    expect(find.byType(CyclistIllustration), findsNothing);
    expect(find.byType(FitterIllustration), findsNothing);
    expect(find.text("You're Ready to Explore!"), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Exact same FaceVerificationScreen
    expect(find.byType(FaceVerificationScreen), findsOneWidget);
    expect(find.text('Verify Your Identity'), findsOneWidget);
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();

    // Aspirant NextOnboardingScreen (no Fitter screens)
    expect(find.byType(ProfessionalRegistrationScreen), findsNothing);
    expect(find.byType(NextOnboardingScreen), findsOneWidget);
    expect(find.text('Learn first. Ride when ready.'), findsOneWidget);
    expect(find.text('Cycling basics'), findsOneWidget);
    await tester.tap(find.text('Continue to the App'));
    await tester.pumpAndSettle();

    // Reaches Aspirant Dashboard (NOT Cyclist or Fitter)
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('ASPIRANT'), findsNothing);
    expect(find.text('ASPIRANT READY'), findsNothing);
    expect(find.text('Explore cycling basics'), findsOneWidget);
    expect(find.text('Explore riding communities'), findsOneWidget);
    expect(find.text('Learn about RideWise roles'), findsOneWidget);
    expect(find.text('Create or build a bike'), findsNothing);
    expect(find.text('Manage fitting practice'), findsNothing);
    expect(find.byKey(const Key('landing_role_switcher')), findsNothing);

    // Persisted account is strictly Aspirant, NOT Cyclist
    final savedAccount = await localAccountService
        .findAccountByEmail('mia.aspirant@ridewise.app');
    expect(savedAccount, isNotNull);
    expect(savedAccount!.roles, const [AccountRole.aspirant]);
    expect(savedAccount.hasRole(AccountRole.cyclist), isFalse);
    expect(savedAccount.hasRole(AccountRole.fitter), isFalse);
    expect(savedAccount.aspirantProfile, isNotNull);
    expect(savedAccount.cyclistProfile, isNull);
    expect(savedAccount.bicycleFitterProfile, isNull);
  });

  testWidgets(
      'Multi-role Cyclist + Bicycle Fitter registration creates ONE account, preserves both profiles, displays combined dashboard, and persists across restart',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final hasher = Pbkdf2PasswordHasher(iterations: 10000);
    LocalAccountService createAccountService() =>
        LocalAccountService(store: store, passwordHasher: hasher);

    await tester.pumpWidget(
      RideWiseApp(localAccountService: createAccountService()),
    );

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    // Select BOTH Cyclist and Bicycle Fitter
    await tester.ensureVisible(find.byKey(const Key('role_card_cyclist')));
    await tester.tap(find.byKey(const Key('role_card_cyclist')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('role_card_fitter')));
    await tester.tap(find.byKey(const Key('role_card_fitter')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Shared personal info collected ONCE
    await _fillPersonalInfoAndContinue(
      tester,
      firstName: 'Elena',
      lastName: 'Cruz',
      username: 'elenadual',
      email: 'elena.dual@ridewise.app',
      mobile: '09178889900',
    );

    // Credentials collected ONCE
    await _fillCredentialsAndCreateAccount(tester, password: 'DualPass123!');

    // Registration Success shows multi-role badge and Bike Fitter illustration
    expect(find.byType(RegistrationSuccessScreen), findsOneWidget);
    expect(find.byType(FitterIllustration), findsOneWidget);
    expect(find.byType(CyclistIllustration), findsNothing);
    expect(find.byType(AspirantIllustration), findsNothing);
    expect(
      find.byKey(const Key('registration_success_multirole_badge')),
      findsOneWidget,
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Face verification -> Professional Registration (since Fitter is included)
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfessionalRegistrationScreen), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('pro_display_name_field')),
      'Elena Cruz · Fit Studio',
    );
    await tester.enterText(
      find.byKey(const Key('pro_shop_name_field')),
      'Cruz Cycling Lab',
    );
    await tester.enterText(
      find.byKey(const Key('pro_business_address_field')),
      '100 Bonifacio High St, Taguig',
    );
    await tester.tap(find.byKey(const Key('pro_registration_continue_button')));
    await tester.pumpAndSettle();

    // Professional Details
    expect(find.byType(ProfessionalDetailsScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('pro_submit_for_review_button')));
    await tester.pumpAndSettle();
    expect(find.text("You're Ready to Explore!"), findsOneWidget);

    await tester.tap(find.byKey(const Key('pro_explore_app_button')));
    await tester.pumpAndSettle();
    expect(find.text('Ride smarter. Fit better.'), findsOneWidget);
    await tester.tap(find.text('Continue to the App'));
    await tester.pumpAndSettle();

    // Verify ONLY ONE account was created
    final accounts = await createAccountService().getRegisteredAccounts();
    expect(accounts.length, 1);
    final saved = accounts.single;
    expect(saved.roles, const [AccountRole.cyclist, AccountRole.fitter]);
    expect(saved.cyclistProfile, isNotNull);
    expect(saved.bicycleFitterProfile, isNotNull);
    expect(saved.professionalDisplayName, 'Elena Cruz · Fit Studio');
    expect(saved.shopOrBusinessName, 'Cruz Cycling Lab');

    // Duplicate email registration must be rejected
    expect(
      () => createAccountService().registerAccount(
        _buildRegistrationData(
          roles: const [AccountRole.cyclist],
          username: 'another_elena',
          email: '  ELENA.DUAL@ridewise.app  ',
          mobileNumber: '09187776655',
        ),
      ),
      throwsA(isA<DuplicateAccountException>()),
    );

    // Dashboard loads combined Cyclist + Fitter view with NO role switcher
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.byKey(const Key('landing_role_switcher')), findsNothing);
    expect(find.byKey(const Key('role_switch_cyclist')), findsNothing);
    expect(find.byKey(const Key('role_switch_fitter')), findsNothing);
    expect(find.text('CYCLIST + BICYCLE FITTER'), findsNothing);
    expect(find.text('CYCLIST + FITTER'), findsNothing);
    expect(find.text('Create or build a bike'), findsOneWidget);
    expect(find.text('Manage fitting practice'), findsOneWidget);

    // Verify both profiles & session preserved
    final restored = await createAccountService().getCurrentAccount();
    expect(restored?.id, saved.id);
    expect(restored?.cyclistProfile, isNotNull);
    expect(restored?.bicycleFitterProfile?.shopOrBusinessName,
        'Cruz Cycling Lab');

    // Close and reopen app -> persists multi-role combined dashboard
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      RideWiseApp(localAccountService: createAccountService()),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('CYCLIST + BICYCLE FITTER'), findsNothing);
    expect(find.text('Create or build a bike'), findsOneWidget);
    expect(find.text('Manage fitting practice'), findsOneWidget);

    // Log out and log back in with single credential -> returns to combined dashboard
    await tester.tap(find.byKey(const Key('landing_logout_button')));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_email_field')),
        matching: find.byType(TextField),
      ),
      'elena.dual@ridewise.app',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_password_field')),
        matching: find.byType(TextField),
      ),
      'DualPass123!',
    );
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.byKey(const Key('landing_role_switcher')), findsNothing);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('CYCLIST + BICYCLE FITTER'), findsNothing);
    expect(find.text('Create or build a bike'), findsOneWidget);
    expect(find.text('Manage fitting practice'), findsOneWidget);
  });

  test(
      'Aspirant permissions are strictly separated from Cyclist and Fitter, and upgradeAccountRoles transitions cleanly',
      () async {
    final store = InMemoryLocalAccountStore();
    final service = LocalAccountService(
      store: store,
      passwordHasher: Pbkdf2PasswordHasher(iterations: 10000),
    );

    final aspirant = await service.registerAccount(
      _buildRegistrationData(
        roles: const [AccountRole.aspirant],
        username: 'aspirant_perm',
        email: 'aspirant.perm@ridewise.app',
      ),
    );

    // Permissions verification
    expect(
      aspirant.hasPermission(AppFeaturePermission.exploreLearningGuides),
      isTrue,
    );
    expect(
      aspirant.hasPermission(AppFeaturePermission.browseCommunities),
      isTrue,
    );
    expect(
      aspirant.hasPermission(AppFeaturePermission.buildBikeProfile),
      isFalse,
    );
    expect(
      aspirant.hasPermission(AppFeaturePermission.bookBikeFit),
      isFalse,
    );
    expect(
      aspirant.hasPermission(AppFeaturePermission.createCommunity),
      isFalse,
    );
    expect(
      aspirant.hasPermission(AppFeaturePermission.manageFittingPractice),
      isFalse,
    );
    expect(
      aspirant.hasPermission(AppFeaturePermission.submitFitterCredentials),
      isFalse,
    );

    // Aspirant cannot submit professional fitter details
    expect(
      () => service.saveProfessionalRegistration(
        accountId: aspirant.id,
        data: _buildRegistrationData(
          roles: const [AccountRole.aspirant],
          username: 'aspirant_perm',
          email: 'aspirant.perm@ridewise.app',
        ),
      ),
      throwsA(isA<LocalStorageException>()),
    );

    // Upgrade Aspirant to Cyclist + Fitter on the SAME account without creating duplicate
    final upgraded = await service.upgradeAccountRoles(
      accountId: aspirant.id,
      targetRoles: const [AccountRole.cyclist, AccountRole.fitter],
    );
    expect(upgraded.id, aspirant.id);
    expect(upgraded.roles, const [AccountRole.cyclist, AccountRole.fitter]);
    expect(upgraded.cyclistProfile, isNotNull);
    expect(upgraded.bicycleFitterProfile, isNotNull);
    expect(upgraded.aspirantProfile, isNull);
    expect((await service.getRegisteredAccounts()).length, 1);
  });

  test('Legacy single-role persisted accounts and sessions remain backward-compatible',
      () async {
    final store = InMemoryLocalAccountStore();
    final hasher = Pbkdf2PasswordHasher(iterations: 10000);
    final passwordHash = hasher.hash('LegacyPass1!');

    // Seed legacy v1 account JSON without `roles` array or nested profiles
    await store.writeString(
      'ridewise_registered_accounts_v1',
      jsonEncode([
        {
          'id': 'legacy_fitter_1',
          'accountType': 'fitter',
          'firstName': 'Leo',
          'lastName': 'Navarro',
          'username': 'leofit',
          'email': 'leo@legacy.app',
          'mobileNumber': '09170001122',
          'dateOfBirth': '1989-08-12',
          'gender': 'Man',
          'createdAt': '2025-12-01T10:00:00.000',
          'professionalDisplayName': 'Leo Fit Pro',
          'shopOrBusinessName': 'Legacy Fit Shop',
          'businessAddress': 'Makati City',
          'yearsOfExperience': '8 Years',
          'specialization': 'Road & Endurance',
          'certifications': [],
          'supportingDocuments': [],
          'professionalSubmitted': true,
        }
      ]),
    );
    await store.writeString(
      'ridewise_account_credentials_v1',
      jsonEncode([
        {
          'accountId': 'legacy_fitter_1',
          'normalizedEmail': 'leo@legacy.app',
          'passwordHash': passwordHash,
          'passwordUpdatedAt': '2025-12-01T10:00:00.000',
          'tokenVersion': 1,
        }
      ]),
    );
    await store.writeString(
      'ridewise_auth_session_v1',
      jsonEncode({
        'sessionId': 'legacy_session_token',
        'accountId': 'legacy_fitter_1',
        'accountType': 'fitter',
        'tokenVersion': 1,
        'rememberMe': true,
        'createdAt': DateTime.now().toIso8601String(),
        'expiresAt': DateTime.now().add(const Duration(days: 7)).toIso8601String(),
      }),
    );

    final service = LocalAccountService(store: store, passwordHasher: hasher);
    final auth = LocalAuthService(localAccountService: service);

    final restored = await auth.restoreAuthenticatedAccount();
    expect(restored, isNotNull);
    expect(restored!.roles, const [AccountRole.fitter]);
    expect(restored.isFitterOnly, isTrue);
    expect(restored.professionalDisplayName, 'Leo Fit Pro');
    expect(restored.shopOrBusinessName, 'Legacy Fit Shop');
    expect(restored.professionalSubmitted, isTrue);

    final session = await auth.getActiveSession();
    expect(session, isNotNull);
    expect(session!.roles, const [AccountRole.fitter]);

    // Sign out and sign back in with legacy account
    await auth.signOut();
    final loginResult = await auth.signIn(
      email: 'leo@legacy.app',
      password: 'LegacyPass1!',
    );
    expect(loginResult.success, isTrue);
    expect(loginResult.account?.roles, const [AccountRole.fitter]);
  });

  testWidgets(
      'Login into Aspirant, Cyclist, Fitter, and Multi-Role routes to the exact expected dashboard',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final hasher = Pbkdf2PasswordHasher(iterations: 10000);
    final service = LocalAccountService(store: store, passwordHasher: hasher);

    await service.registerAccount(
      _buildRegistrationData(
        roles: const [AccountRole.aspirant],
        username: 'user_asp',
        email: 'asp@ridewise.app',
        mobileNumber: '09170000001',
        firstName: 'Aspi',
        lastName: 'Rant',
      ),
    );
    await service.registerAccount(
      _buildRegistrationData(
        roles: const [AccountRole.cyclist],
        username: 'user_cyc',
        email: 'cyc@ridewise.app',
        mobileNumber: '09170000002',
        firstName: 'Cy',
        lastName: 'Clist',
      ),
    );
    await service.registerAccount(
      _buildRegistrationData(
        roles: const [AccountRole.fitter],
        username: 'user_fit',
        email: 'fit@ridewise.app',
        mobileNumber: '09170000003',
        firstName: 'Bi',
        lastName: 'Fitter',
      ),
    );
    await service.registerAccount(
      _buildRegistrationData(
        roles: const [AccountRole.cyclist, AccountRole.fitter],
        username: 'user_both',
        email: 'both@ridewise.app',
        mobileNumber: '09170000004',
        firstName: 'Bo',
        lastName: 'Th',
      ),
    );
    await service.clearSession();

    await tester.pumpWidget(
      RideWiseApp(localAccountService: service),
    );
    await tester.pumpAndSettle();

    Future<void> loginAs(String email) async {
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('sign_in_email_field')),
          matching: find.byType(TextField),
        ),
        email,
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('sign_in_password_field')),
          matching: find.byType(TextField),
        ),
        'RiderPass12!',
      );
      await tester.tap(find.byKey(const Key('sign_in_submit_button')));
      await tester.pumpAndSettle();
    }

    // Aspirant login -> Aspirant dashboard
    await loginAs('asp@ridewise.app');
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('ASPIRANT'), findsNothing);
    expect(find.text('ASPIRANT READY'), findsNothing);
    expect(find.text('Explore cycling basics'), findsOneWidget);
    expect(find.byKey(const Key('landing_role_switcher')), findsNothing);
    await tester.tap(find.byKey(const Key('landing_logout_button')));
    await tester.pumpAndSettle();

    // Cyclist login -> Cyclist dashboard
    await loginAs('cyc@ridewise.app');
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('CYCLIST'), findsNothing);
    expect(find.text('CYCLIST READY'), findsNothing);
    expect(find.text('Create or build a bike'), findsOneWidget);
    expect(find.byKey(const Key('landing_role_switcher')), findsNothing);
    await tester.tap(find.byKey(const Key('landing_logout_button')));
    await tester.pumpAndSettle();

    // Bicycle Fitter login -> Bicycle Fitter dashboard
    await loginAs('fit@ridewise.app');
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('BICYCLE FITTER'), findsNothing);
    expect(find.text('FITTER READY'), findsNothing);
    expect(find.text('Manage fitting practice'), findsOneWidget);
    expect(find.byKey(const Key('landing_role_switcher')), findsNothing);
    await tester.tap(find.byKey(const Key('landing_logout_button')));
    await tester.pumpAndSettle();

    // Cyclist + Bicycle Fitter login -> Combined multi-role dashboard (no switcher)
    await loginAs('both@ridewise.app');
    expect(find.byKey(const Key('landing_role_switcher')), findsNothing);
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('CYCLIST + BICYCLE FITTER'), findsNothing);
    expect(find.text('CYCLIST + FITTER'), findsNothing);
    expect(find.text('Create or build a bike'), findsOneWidget);
    expect(find.text('Manage fitting practice'), findsOneWidget);
  });

  testWidgets(
      'Success screens show "You\'re Ready to Explore!" and NextOnboardingScreen renders distinct content per role',
      (WidgetTester tester) async {
    LocalAccount buildAccount(List<AccountRole> roles) => LocalAccount(
          id: 'role_${roles.map((r) => r.apiValue).join('_')}',
          roles: roles,
          firstName: 'Alex',
          lastName: 'Morgan',
          username: 'alex',
          email: 'alex@ridewise.app',
          mobileNumber: '09171234567',
          dateOfBirth: DateTime(1995, 5, 10),
          gender: 'Woman',
          createdAt: DateTime(2026, 1, 1),
        );

    // RegistrationSuccessScreen and ProfessionalSubmissionSuccessScreen both say "You're Ready to Explore!"
    await tester.pumpWidget(
      MaterialApp(
        home: ProfessionalSubmissionSuccessScreen(
          account: buildAccount(const [AccountRole.fitter]),
          onExploreApp: () {},
        ),
      ),
    );
    expect(find.text("You're Ready to Explore!"), findsOneWidget);
    expect(find.text("You're Ready to Ride!"), findsNothing);

    // 1. Aspirant NextOnboardingScreen
    await tester.pumpWidget(
      MaterialApp(
        home: NextOnboardingScreen(
          account: buildAccount(const [AccountRole.aspirant]),
        ),
      ),
    );
    expect(find.text('YOUR ASPIRANT JOURNEY'), findsOneWidget);
    expect(find.text('Learn first. Ride when ready.'), findsOneWidget);
    expect(find.text('Cycling basics'), findsOneWidget);
    expect(find.text('Riding communities'), findsOneWidget);
    expect(find.text('RideWise roles'), findsOneWidget);
    expect(find.text('Better fit. Better rides.'), findsNothing);

    // 2. Cyclist NextOnboardingScreen
    await tester.pumpWidget(
      MaterialApp(
        home: NextOnboardingScreen(
          account: buildAccount(const [AccountRole.cyclist]),
        ),
      ),
    );
    expect(find.text('YOUR CYCLING PROFILE'), findsOneWidget);
    expect(find.text('Better fit. Better rides.'), findsOneWidget);
    expect(find.text('Your body'), findsOneWidget);
    expect(find.text('Your riding style'), findsOneWidget);
    expect(find.text('Your preferences'), findsOneWidget);
    expect(find.text('Practice profile'), findsNothing);

    // 3. Bicycle Fitter NextOnboardingScreen
    await tester.pumpWidget(
      MaterialApp(
        home: NextOnboardingScreen(
          account: buildAccount(const [AccountRole.fitter]),
        ),
      ),
    );
    expect(find.text('YOUR FITTER WORKSPACE'), findsOneWidget);
    expect(find.text('Share expertise. Elevate rides.'), findsOneWidget);
    expect(find.text('Practice profile'), findsOneWidget);
    expect(find.text('Credentials & review'), findsOneWidget);
    expect(find.text('Cyclist connections'), findsOneWidget);
    expect(find.text('Your body'), findsNothing);

    // 4. Multi-role (Cyclist + Bicycle Fitter) NextOnboardingScreen
    await tester.pumpWidget(
      MaterialApp(
        home: NextOnboardingScreen(
          account: buildAccount(
            const [AccountRole.cyclist, AccountRole.fitter],
          ),
        ),
      ),
    );
    expect(find.text('YOUR DUAL PROFILE'), findsOneWidget);
    expect(find.text('Ride smarter. Fit better.'), findsOneWidget);
    expect(find.text('Your riding profile'), findsOneWidget);
    expect(find.text('Your fitting practice'), findsOneWidget);
    expect(find.text('Community & connections'), findsOneWidget);
    expect(find.text('Cycling basics'), findsNothing);
  });

  testWidgets(
      'PersonalInfoScreen and LocalAccountService disallow numbers in first name and last name',
      (WidgetTester tester) async {
    final registrationData = RegistrationData()
      ..setRole(AccountRole.cyclist);
    var continued = false;

    await tester.pumpWidget(
      MaterialApp(
        home: PersonalInfoScreen(
          registrationData: registrationData,
          onContinue: () => continued = true,
        ),
      ),
    );

    final textFields = find.byType(TextField);

    // Typing numbers into First name and Last name is stripped by input formatters
    await tester.enterText(textFields.at(0), 'Alex123');
    await tester.enterText(textFields.at(1), 'Morgan456');
    await tester.pumpAndSettle();
    expect(registrationData.firstName, 'Alex');
    expect(registrationData.lastName, 'Morgan');
    expect(find.text('Alex'), findsOneWidget);
    expect(find.text('Morgan'), findsOneWidget);

    // Letters, spaces, hyphens, and apostrophes remain allowed
    await tester.enterText(textFields.at(0), 'Mary-Jane');
    await tester.enterText(textFields.at(1), "O'Connor");
    await tester.pumpAndSettle();
    expect(registrationData.firstName, 'Mary-Jane');
    expect(registrationData.lastName, "O'Connor");

    // Pre-populated numeric names are rejected by form validation
    final invalidData = _buildRegistrationData(
      roles: const [AccountRole.cyclist],
      username: 'validuser',
      email: 'valid@ridewise.app',
      firstName: 'Alex9',
      lastName: 'Morgan0',
    );
    continued = false;
    await tester.pumpWidget(
      MaterialApp(
        home: PersonalInfoScreen(
          registrationData: invalidData,
          onContinue: () => continued = true,
        ),
      ),
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(continued, isFalse);
    expect(find.text('First name cannot contain numbers'), findsOneWidget);
    expect(find.text('Last name cannot contain numbers'), findsOneWidget);

    // Service layer also rejects numbers in first or last name
    final service = LocalAccountService(
      store: InMemoryLocalAccountStore(),
      passwordHasher: Pbkdf2PasswordHasher(iterations: 10000),
    );
    expect(
      () => service.registerAccount(invalidData),
      throwsA(isA<LocalStorageException>()),
    );
  });

  testWidgets(
      'Registration progress bar advances sequentially 1/6 -> 2/6 -> 3/6 -> 4/6 -> 5/6 -> 6/6 when face scan is skipped',
      (WidgetTester tester) async {
    void expectProgressBars({
      required int active,
      required int total,
    }) {
      for (var i = 1; i <= total; i++) {
        final expectedState = i <= active ? 'active' : 'inactive';
        final unexpectedState = i <= active ? 'inactive' : 'active';
        expect(
          find.byKey(Key('registration_progress_bar_${i}_$expectedState')),
          findsOneWidget,
        );
        expect(
          find.byKey(Key('registration_progress_bar_${i}_$unexpectedState')),
          findsNothing,
        );
      }
      expect(
        find.byKey(Key('registration_progress_bar_${total + 1}_active')),
        findsNothing,
      );
      expect(
        find.byKey(Key('registration_progress_bar_${total + 1}_inactive')),
        findsNothing,
      );
    }

    final store = InMemoryLocalAccountStore();
    final localAccountService = LocalAccountService(
      store: store,
      passwordHasher: Pbkdf2PasswordHasher(iterations: 10000),
    );
    final registrationService =
        LocalRegistrationService(localAccountService: localAccountService);

    await tester.pumpWidget(
      RideWiseApp(
        localAccountService: localAccountService,
        registrationService: registrationService,
      ),
    );

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    // Step 1: ChooseAccountScreen -> 1/6 highlighted
    expect(find.byType(ChooseAccountScreen), findsOneWidget);
    expectProgressBars(active: 1, total: 6);

    await tester.ensureVisible(find.byKey(const Key('role_card_cyclist')));
    await tester.tap(find.byKey(const Key('role_card_cyclist')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 2: PersonalInfoScreen -> 2/6 highlighted
    expect(find.byType(PersonalInfoScreen), findsOneWidget);
    expectProgressBars(active: 2, total: 6);

    await _fillPersonalInfoAndContinue(
      tester,
      firstName: 'Alex',
      lastName: 'Morgan',
      username: 'alexprogress',
      email: 'alex.progress@ridewise.app',
    );

    // Step 3: AccountCredentialsScreen -> 3/6 highlighted
    expect(find.byType(AccountCredentialsScreen), findsOneWidget);
    expectProgressBars(active: 3, total: 6);

    await _fillCredentialsAndCreateAccount(tester, password: 'ProgressPass1!');

    // Step 4: RegistrationSuccessScreen ("You're Ready to Explore!") -> 4/6 highlighted
    expect(find.byType(RegistrationSuccessScreen), findsOneWidget);
    expect(find.text("You're Ready to Explore!"), findsOneWidget);
    expectProgressBars(active: 4, total: 6);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 5: FaceVerificationScreen ("Verify Your Identity") -> 5/6 highlighted
    expect(find.byType(FaceVerificationScreen), findsOneWidget);
    expectProgressBars(active: 5, total: 6);

    // Skipping face scan -> Step 6: NextOnboardingScreen -> all 6/6 highlighted
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();
    expect(find.byType(NextOnboardingScreen), findsOneWidget);
    expectProgressBars(active: 6, total: 6);
  });

  testWidgets(
      'Role selection cards use updated images and switch image border when selected',
      (WidgetTester tester) async {
    final registrationData = RegistrationData();

    await tester.pumpWidget(
      MaterialApp(
        home: ChooseAccountScreen(
          registrationData: registrationData,
          onContinue: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final aspirantWidget =
        tester.widget<AspirantIllustration>(find.byType(AspirantIllustration));
    final cyclistWidget =
        tester.widget<CyclistIllustration>(find.byType(CyclistIllustration));
    final fitterWidget =
        tester.widget<FitterIllustration>(find.byType(FitterIllustration));

    expect(aspirantWidget.borderColor, AppColors.cardBorder);
    expect(cyclistWidget.borderColor, AppColors.cardBorder);
    expect(fitterWidget.borderColor, AppColors.cardBorder);

    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    final assetNames = images
        .map((img) => (img.image as AssetImage).assetName)
        .toList();
    expect(
      assetNames,
      containsAll([
        'assets/images/updated/aspirant.png',
        'assets/images/updated/cyclist.png',
        'assets/images/updated/bike_fitter.png',
      ]),
    );

    // Selecting Cyclist switches CyclistIllustration border to brandDarkGreen
    await tester.ensureVisible(find.byKey(const Key('role_card_cyclist')));
    await tester.tap(find.byKey(const Key('role_card_cyclist')));
    await tester.pumpAndSettle();

    final selectedCyclist =
        tester.widget<CyclistIllustration>(find.byType(CyclistIllustration));
    final unselectedFitter =
        tester.widget<FitterIllustration>(find.byType(FitterIllustration));
    expect(selectedCyclist.borderColor, AppColors.brandDarkGreen);
    expect(selectedCyclist.borderWidth, 2.0);
    expect(unselectedFitter.borderColor, AppColors.cardBorder);
    expect(unselectedFitter.borderWidth, 1.5);
  });

  testWidgets(
      'RegistrationSuccessScreen and ProfessionalSubmissionSuccessScreen show cyclist_fitter.png for multi-role accounts with a clear border',
      (WidgetTester tester) async {
    final now = DateTime(2026, 12, 1);
    final multiRoleAccount = LocalAccount(
      id: 'multi-1',
      roles: const [AccountRole.cyclist, AccountRole.fitter],
      firstName: 'Alex',
      lastName: 'Morgan',
      username: 'alexmulti',
      email: 'alex.multi@ridewise.app',
      mobileNumber: '+639171234567',
      dateOfBirth: DateTime(1995, 5, 10),
      gender: 'Woman',
      createdAt: now,
      cyclistProfile: CyclistProfile(createdAt: now),
      bicycleFitterProfile: const BicycleFitterProfile(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RegistrationSuccessScreen(
          account: multiRoleAccount,
          onContinue: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CyclistFitterIllustration), findsOneWidget);
    final successImage = tester.widget<Image>(find.byType(Image).first);
    expect(
      (successImage.image as AssetImage).assetName,
      'assets/images/updated/cyclist_fitter.png',
    );
    final successIllustration = tester.widget<CyclistFitterIllustration>(
      find.byType(CyclistFitterIllustration),
    );
    expect(successIllustration.borderColor, AppColors.cardBorder);

    await tester.pumpWidget(
      MaterialApp(
        home: ProfessionalSubmissionSuccessScreen(
          account: multiRoleAccount,
          onExploreApp: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CyclistFitterIllustration), findsOneWidget);
    final proSuccessImage = tester.widget<Image>(find.byType(Image).first);
    expect(
      (proSuccessImage.image as AssetImage).assetName,
      'assets/images/updated/cyclist_fitter.png',
    );
  });
}
