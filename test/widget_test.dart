import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ridewise/main.dart';
import 'package:ridewise/models/auth_models.dart';
import 'package:ridewise/models/face_verification_models.dart';
import 'package:ridewise/models/id_document_type.dart';
import 'package:ridewise/models/local_account.dart';
import 'package:ridewise/models/professional_document.dart';
import 'package:ridewise/models/registration_data.dart';
import 'package:ridewise/screens/account_credentials_screen.dart';
import 'package:ridewise/screens/auth/forgot_password_screen.dart';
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
import 'package:ridewise/services/face_verification_service.dart';
import 'package:ridewise/services/local_account_service.dart';
import 'package:ridewise/services/ocr_service.dart';
import 'package:ridewise/services/password_hasher.dart';
import 'package:ridewise/services/professional_document_picker_service.dart';
import 'package:ridewise/services/registration_service.dart';
import 'package:ridewise/utils/philippine_phone_utils.dart';
import 'package:ridewise/widgets/cyclist_illustration.dart';
import 'package:ridewise/widgets/fitter_illustration.dart';

RegistrationData _buildValidRegistrationData({
  AccountRole role = AccountRole.cyclist,
  String username = 'alexrides',
  String email = 'alex.morgan@example.com',
  String mobileNumber = '0917 123 4567',
}) {
  return RegistrationData()
    ..setRole(role)
    ..updatePersonalInfo(
      firstName: 'Alex',
      lastName: 'Morgan',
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

void main() {
  testWidgets('Welcome screen renders and Sign In navigates to SignInScreen',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    await tester.pumpWidget(
      RideWiseApp(
        localAccountService: LocalAccountService(store: store),
      ),
    );

    expect(find.textContaining('Find the Right Bike.'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Already Have an Account? Sign In'), findsOneWidget);

    await tester.tap(find.text('Already Have an Account? Sign In'));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.text('WELCOME BACK'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Account selection gates Continue and preserves choice',
      (WidgetTester tester) async {
    final registrationData = RegistrationData();
    var continued = false;

    await tester.pumpWidget(
      MaterialApp(
        home: ChooseAccountScreen(
          registrationData: registrationData,
          onContinue: () => continued = true,
        ),
      ),
    );

    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(continued, isFalse);

    await tester.ensureVisible(find.text("I'm a Bicycle Fitter"));
    await tester.tap(find.text("I'm a Bicycle Fitter"));
    await tester.pumpAndSettle();
    expect(registrationData.role, AccountRole.fitter);

    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(continued, isTrue);
  });

  testWidgets(
      'Personal info validates required fields and Scan ID is visual-only',
      (WidgetTester tester) async {
    final registrationData = RegistrationData();
    var continued = false;

    await tester.pumpWidget(
      MaterialApp(
        home: PersonalInfoScreen(
          registrationData: registrationData,
          onContinue: () => continued = true,
        ),
      ),
    );

    await tester.tap(find.text('Scan ID to Autofill Information'));
    await tester.pump();
    expect(registrationData.firstName, isEmpty);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(continued, isFalse);
    expect(find.text('First name is required'), findsOneWidget);
    expect(find.text('Last name is required'), findsOneWidget);
    expect(find.text('Username is required'), findsOneWidget);
    expect(find.text('Email address is required'), findsOneWidget);
    expect(find.text('Mobile number is required'), findsOneWidget);
    expect(find.text('Date of birth is required'), findsOneWidget);
    expect(find.text('Please select a gender'), findsOneWidget);
  });

  test('LocalAccountService persists without password and rejects duplicates',
      () async {
    final store = InMemoryLocalAccountStore();
    final service = LocalAccountService(store: store);

    final cyclistData = _buildValidRegistrationData(
      role: AccountRole.cyclist,
      username: 'AlexRides',
      email: 'Alex@RideWise.com',
    );
    final saved = await service.registerAccount(cyclistData);

    expect(saved.accountType, AccountRole.cyclist);
    expect(saved.username, 'AlexRides');
    expect(saved.email, 'Alex@RideWise.com');

    // Verify password is never stored in persisted JSON
    final serializedAll = store.rawEntries.values.join(' ');
    expect(serializedAll.contains('RiderPass12!'), isFalse);

    // Verify data persists across a fresh LocalAccountService instance
    final reloadedService = LocalAccountService(store: store);
    final current = await reloadedService.getCurrentAccount();
    expect(current, isNotNull);
    expect(current!.username, 'AlexRides');

    // Reject case-insensitive duplicate username
    expect(
      () => service.registerAccount(
        _buildValidRegistrationData(
          username: 'alexrides',
          email: 'other@ridewise.com',
          mobileNumber: '0918 222 3333',
        ),
      ),
      throwsA(isA<DuplicateAccountException>()),
    );

    // Reject case-insensitive duplicate email
    expect(
      () => service.registerAccount(
        _buildValidRegistrationData(
          username: 'new_rider',
          email: 'ALEX@ridewise.com',
          mobileNumber: '0918 222 4444',
        ),
      ),
      throwsA(isA<DuplicateAccountException>()),
    );

    // Reject duplicate mobile number
    expect(
      () => service.registerAccount(
        _buildValidRegistrationData(
          username: 'another_rider',
          email: 'another@ridewise.com',
          mobileNumber: '09171234567',
        ),
      ),
      throwsA(isA<DuplicateAccountException>()),
    );
  });

  testWidgets(
      'RegistrationSuccessScreen shows dynamic Cyclist vs Fitter illustration',
      (WidgetTester tester) async {
    final cyclistAccount = LocalAccount(
      id: '1',
      accountType: AccountRole.cyclist,
      firstName: 'Alex',
      lastName: 'Morgan',
      username: 'alex',
      email: 'alex@example.com',
      mobileNumber: '09171234567',
      dateOfBirth: DateTime(1995, 5, 10),
      gender: 'Woman',
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RegistrationSuccessScreen(
          account: cyclistAccount,
          onContinue: () {},
        ),
      ),
    );
    expect(find.byType(CyclistIllustration), findsOneWidget);
    expect(find.byType(FitterIllustration), findsNothing);
    expect(find.text("You're Ready to Explore!"), findsOneWidget);

    final fitterAccount = LocalAccount(
      id: '2',
      accountType: AccountRole.fitter,
      firstName: 'Sam',
      lastName: 'Lee',
      username: 'samfit',
      email: 'sam@example.com',
      mobileNumber: '09185550199',
      dateOfBirth: DateTime(1990, 3, 20),
      gender: 'Man',
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RegistrationSuccessScreen(
          account: fitterAccount,
          onContinue: () {},
        ),
      ),
    );
    expect(find.byType(FitterIllustration), findsOneWidget);
    expect(find.byType(CyclistIllustration), findsNothing);
    expect(find.text("You're Ready to Explore!"), findsOneWidget);
  });

  testWidgets(
      'Extended flow: Create Account -> Success -> Face Verification -> Skip -> Next Onboarding',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final localAccountService = LocalAccountService(store: store);
    final registrationService =
        LocalRegistrationService(localAccountService: localAccountService);
    final registrationData = _buildValidRegistrationData(
      role: AccountRole.fitter,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => AccountCredentialsScreen(
            registrationData: registrationData,
            registrationService: registrationService,
            onRegistrationSuccess: (account) {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => RegistrationSuccessScreen(
                    account: account,
                    onContinue: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => FaceVerificationScreen(
                            account: account,
                            onSkip: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => NextOnboardingScreen(
                                    account: account,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    // Create Account saves locally and navigates to Registration Success
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    expect(find.text("You're Ready to Explore!"), findsOneWidget);
    expect(find.byType(FitterIllustration), findsOneWidget);

    // Continue goes to Face Verification
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Verify Your Identity'), findsOneWidget);

    // Start Face Verification does nothing
    await tester.tap(find.text('Start Face Verification'));
    await tester.pumpAndSettle();
    expect(find.text('Verify Your Identity'), findsOneWidget);

    // Skip for Now goes directly to Next Onboarding Screen (Fitter role content)
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();
    expect(find.text('Share expertise. Elevate rides.'), findsOneWidget);
    expect(find.text('Practice profile'), findsOneWidget);
    expect(find.text('Credentials & review'), findsOneWidget);
    expect(find.text('Cyclist connections'), findsOneWidget);
  });

  testWidgets(
      'SignInScreen handles inputs, visibility toggle, Remember Me, and Forgot password',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SignInScreen(),
      ),
    );

    expect(find.text('WELCOME BACK'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(
      find.text('Pick up where you left off with your rides and bike fits.'),
      findsOneWidget,
    );
    expect(find.text('Remember me'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create a RideWise Account'), findsOneWidget);
    expect(find.textContaining('Terms of Service'), findsOneWidget);

    // Email input with email keyboard type
    final emailTextField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('sign_in_email_field')),
        matching: find.byType(TextField),
      ),
    );
    expect(emailTextField.keyboardType, TextInputType.emailAddress);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_email_field')),
        matching: find.byType(TextField),
      ),
      'rider@ridewise.app',
    );
    expect(find.text('rider@ridewise.app'), findsOneWidget);

    // Password input & visibility toggle
    final passwordFinder = find.descendant(
      of: find.byKey(const Key('sign_in_password_field')),
      matching: find.byType(TextField),
    );
    await tester.enterText(passwordFinder, 'SecretPass123!');
    expect(tester.widget<TextField>(passwordFinder).obscureText, isTrue);

    await tester.tap(find.byKey(const Key('sign_in_password_visibility_toggle')));
    await tester.pump();
    expect(tester.widget<TextField>(passwordFinder).obscureText, isFalse);

    await tester.tap(find.byKey(const Key('sign_in_password_visibility_toggle')));
    await tester.pump();
    expect(tester.widget<TextField>(passwordFinder).obscureText, isTrue);

    // Remember me toggle (check and uncheck)
    final rememberCheckIcon = find.descendant(
      of: find.byKey(const Key('sign_in_remember_me')),
      matching: find.byIcon(Icons.check_rounded),
    );
    final rememberSemantics =
        find.byKey(const Key('sign_in_remember_me_semantics'));

    expect(rememberCheckIcon, findsNothing);
    expect(
      tester.widget<Semantics>(rememberSemantics).properties.checked,
      isFalse,
    );

    await tester.tap(find.byKey(const Key('sign_in_remember_me')));
    await tester.pumpAndSettle();
    expect(rememberCheckIcon, findsOneWidget);
    expect(
      tester.widget<Semantics>(rememberSemantics).properties.checked,
      isTrue,
    );

    await tester.tap(find.byKey(const Key('sign_in_remember_me')));
    await tester.pumpAndSettle();
    expect(rememberCheckIcon, findsNothing);
    expect(
      tester.widget<Semantics>(rememberSemantics).properties.checked,
      isFalse,
    );

    // Forgot password navigates to ForgotPasswordScreen
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
  });

  testWidgets(
      'SignInScreen navigation: validates empty fields, Sign In -> LandingScreen, Create Account -> ChooseAccountScreen, Log out -> SignInScreen, Close -> WelcomeScreen',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final accountService = LocalAccountService(store: store);
    await tester.pumpWidget(
      RideWiseApp(
        localAccountService: accountService,
      ),
    );

    // Welcome -> Sign In
    await tester.tap(find.text('Already Have an Account? Sign In'));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);

    // Empty fields trigger validation and block navigation
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('Email address is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
    expect(find.byType(LandingScreen), findsNothing);

    // Close (X) -> Welcome
    await tester.tap(find.byKey(const Key('sign_in_close_button')));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsNothing);
    expect(find.textContaining('Find the Right Bike.'), findsOneWidget);

    // Welcome -> Sign In -> Create a RideWise Account -> ChooseAccountScreen
    await tester.tap(find.text('Already Have an Account? Sign In'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sign_in_create_account_button')));
    await tester.pumpAndSettle();
    expect(find.byType(ChooseAccountScreen), findsOneWidget);
    expect(find.text("I'm a Cyclist"), findsOneWidget);
    expect(find.text("I'm a Bicycle Fitter"), findsOneWidget);

    // Register an account locally (cleared session so user signs in)
    await accountService.registerAccount(_buildValidRegistrationData());
    await accountService.clearSession();

    // Back from ChooseAccountScreen -> SignInScreen -> Sign In -> LandingScreen
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_email_field')),
        matching: find.byType(TextField),
      ),
      'alex.morgan@example.com',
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
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('CYCLIST'), findsNothing);
    expect(find.text('CYCLIST READY'), findsNothing);
    expect(find.byKey(const Key('landing_logout_button')), findsOneWidget);

    // Log out from LandingScreen -> returns to SignInScreen
    await tester.tap(find.byKey(const Key('landing_logout_button')));
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsNothing);
    expect(find.byType(SignInScreen), findsOneWidget);

    // Close (X) from root SignInScreen -> returns to WelcomeScreen
    await tester.tap(find.byKey(const Key('sign_in_close_button')));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsNothing);
    expect(find.textContaining('Find the Right Bike.'), findsOneWidget);
  });

  testWidgets('SignInScreen adapts to small screens and keyboard insets without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: SignInScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('LandingScreen mobile layout supports selection, skip, continue, and drawer',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: LandingScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ACCOUNT READY'), findsNothing);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('Create or build a bike'), findsOneWidget);
    expect(find.text('Discover communities'), findsOneWidget);
    expect(find.text('Find a professional fitter'), findsOneWidget);
    expect(find.text('Choose an option →'), findsOneWidget);

    // Select first option card
    await tester.tap(find.text('Create or build a bike'));
    await tester.pumpAndSettle();
    expect(find.text('Start building →'), findsOneWidget);

    // Continue triggers snackbar
    await tester.tap(find.text('Start building →'));
    await tester.pumpAndSettle();
    expect(find.text('Proceeding to: Create or build a bike'), findsOneWidget);

    // Skip triggers snackbar
    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();
    expect(find.text('Skipped onboarding preferences'), findsOneWidget);

    // Open mobile drawer and verify sidebar content
    await tester.tap(find.byTooltip('Open Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Discover Community'), findsOneWidget);
    expect(find.text('Start a Community'), findsOneWidget);
    expect(find.text('RIDE TOGETHER'), findsOneWidget);
  });

  testWidgets('LandingScreen desktop layout renders inline sidebar without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: LandingScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Discover Community'), findsOneWidget);
    expect(find.text('ACCOUNT READY'), findsNothing);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('Log out'), findsOneWidget);
    expect(find.text('Create or build a bike'), findsOneWidget);
    expect(find.text('Discover communities'), findsOneWidget);
    expect(find.text('Find a professional fitter'), findsOneWidget);
  });

  testWidgets('LandingScreen header logout button fits narrow 320px screens without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var loggedOut = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LandingScreen(
          onLogout: () => loggedOut = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('landing_logout_button')));
    await tester.pump();
    expect(loggedOut, isTrue);
  });

  test('RegistrationData defines exact 20 years and 3 specialization options', () {
    expect(RegistrationData.yearsOfExperienceOptions.length, 20);
    expect(RegistrationData.yearsOfExperienceOptions.first, '1 Year');
    expect(RegistrationData.yearsOfExperienceOptions[1], '2 Years');
    expect(RegistrationData.yearsOfExperienceOptions.last, '20+ Years');
    expect(
      RegistrationData.specializationOptions,
      const [
        'Road & Endurance',
        'Triathlon & Time Trial (Aero)',
        'Off-Road (MTB, Gravel, Cyclocross)',
      ],
    );
  });

  testWidgets(
      'Bicycle Fitter flow: FaceVerification Skip -> ProfessionalRegistration -> ProfessionalDetails -> SubmissionSuccess -> NextOnboardingScreen',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final localAccountService = LocalAccountService(store: store);
    final registrationData = _buildValidRegistrationData(
      role: AccountRole.fitter,
      username: 'cadencefit',
      email: 'fitter@cadence.com',
    );
    final account = await localAccountService.registerAccount(registrationData);
    final fakePicker = _FakeProfessionalDocumentPicker(
      certResults: [
        const DocumentPickResult(
          documents: [
            ProfessionalDocument(
              name: 'BikeFit certification.pdf',
              path: '/tmp/BikeFit certification.pdf',
              sizeBytes: 1887436,
              extension: 'pdf',
            ),
          ],
        ),
      ],
      supportingResults: [
        const DocumentPickResult(
          documents: [
            ProfessionalDocument(
              name: 'BusinessPermit.pdf',
              path: '/tmp/BusinessPermit.pdf',
              sizeBytes: 512000,
              extension: 'pdf',
            ),
            ProfessionalDocument(
              name: 'WorkshopPhoto.jpg',
              path: '/tmp/WorkshopPhoto.jpg',
              sizeBytes: 245760,
              extension: 'jpg',
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => FaceVerificationScreen(
            account: account,
            onSkip: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ProfessionalRegistrationScreen(
                    registrationData: registrationData,
                    onSkip: () {},
                    onContinue: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ProfessionalDetailsScreen(
                            account: account,
                            registrationData: registrationData,
                            localAccountService: localAccountService,
                            documentPicker: fakePicker,
                            onSubmitSuccess: (updatedAccount) {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      ProfessionalSubmissionSuccessScreen(
                                    account: updatedAccount,
                                    onExploreApp: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => NextOnboardingScreen(
                                            account: updatedAccount,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    // Start Face Verification remains non-functional
    await tester.tap(find.text('Start Face Verification'));
    await tester.pumpAndSettle();
    expect(find.text('Verify Your Identity'), findsOneWidget);

    // Skip on Face Verification opens Professional Registration (1 of 2)
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfessionalRegistrationScreen), findsOneWidget);
    expect(find.text('PROFESSIONAL / 1 OF 2'), findsOneWidget);
    expect(find.text('Your expertise.\nTheir better ride.'), findsOneWidget);

    // Validates required fields before continuing
    await tester.tap(find.byKey(const Key('pro_registration_continue_button')));
    await tester.pumpAndSettle();
    expect(find.text('Professional display name is required'), findsOneWidget);
    expect(find.text('Shop or business name is required'), findsOneWidget);
    expect(find.text('Business address is required'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('pro_display_name_field')),
      'Alex Morgan · Bicycle Fitter',
    );
    await tester.enterText(
      find.byKey(const Key('pro_shop_name_field')),
      'Cadence Fit Studio',
    );
    await tester.enterText(
      find.byKey(const Key('pro_business_address_field')),
      '1840 Market Street, San Francisco, CA',
    );

    await tester.tap(find.byKey(const Key('pro_registration_continue_button')));
    await tester.pumpAndSettle();

    // Professional Details (2 of 2) with NO Skip button
    expect(find.byType(ProfessionalDetailsScreen), findsOneWidget);
    expect(find.text('PROFESSIONAL / 2 OF 2'), findsOneWidget);
    expect(find.text('Built on experience'), findsOneWidget);
    expect(find.textContaining('Skip'), findsNothing);

    // Select Years of experience
    await tester.tap(find.byKey(const Key('pro_years_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 Years').last);
    await tester.pumpAndSettle();

    // Select Specialization
    await tester.tap(find.byKey(const Key('pro_specialization_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Road & Endurance').last);
    await tester.pumpAndSettle();

    // Upload PDF certification
    await tester.ensureVisible(
      find.byKey(const Key('pro_upload_certification_card')),
    );
    await tester.tap(find.byKey(const Key('pro_upload_certification_card')));
    await tester.pumpAndSettle();
    expect(find.text('BikeFit certification.pdf'), findsOneWidget);
    expect(find.textContaining('Ready to submit'), findsOneWidget);

    // Upload supporting documents (PDF + image)
    await tester.ensureVisible(
      find.byKey(const Key('pro_upload_supporting_card')),
    );
    await tester.tap(find.byKey(const Key('pro_upload_supporting_card')));
    await tester.pumpAndSettle();
    expect(find.text('BusinessPermit.pdf'), findsOneWidget);
    expect(find.text('WorkshopPhoto.jpg'), findsOneWidget);

    // Remove one supporting document and verify certification remains preserved
    await tester.ensureVisible(
      find.byKey(const Key('pro_remove_supporting_1')),
    );
    await tester.tap(find.byKey(const Key('pro_remove_supporting_1')));
    await tester.pumpAndSettle();
    expect(find.text('WorkshopPhoto.jpg'), findsNothing);
    expect(find.text('BusinessPermit.pdf'), findsOneWidget);
    expect(find.text('BikeFit certification.pdf'), findsOneWidget);

    // Submit for Review -> Submission Success
    await tester.tap(find.byKey(const Key('pro_submit_for_review_button')));
    await tester.pumpAndSettle();
    expect(find.byType(ProfessionalSubmissionSuccessScreen), findsOneWidget);
    expect(find.text("You're Ready to Explore!"), findsOneWidget);
    expect(find.text('Personal identity'), findsOneWidget);
    expect(find.text('Not Verified'), findsOneWidget);
    expect(find.text('Professional credentials'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(
      find.text('Professional credentials are under review.'),
      findsOneWidget,
    );

    // Verify local persistence preserved professional data
    final persisted = await localAccountService.getCurrentAccount();
    expect(persisted, isNotNull);
    expect(persisted!.professionalSubmitted, isTrue);
    expect(persisted.yearsOfExperience, '5 Years');
    expect(persisted.specialization, 'Road & Endurance');
    expect(persisted.certifications.single.name, 'BikeFit certification.pdf');
    expect(persisted.supportingDocuments.single.name, 'BusinessPermit.pdf');

    // Explore the App -> Existing final onboarding page (Fitter content)
    await tester.tap(find.byKey(const Key('pro_explore_app_button')));
    await tester.pumpAndSettle();
    expect(find.byType(NextOnboardingScreen), findsOneWidget);
    expect(find.text('Share expertise. Elevate rides.'), findsOneWidget);

    // Continue to the App -> LandingScreen
    await tester.tap(find.text('Continue to the App'));
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
  });

  testWidgets(
      'Cyclist flow skips Face Verification directly to NextOnboardingScreen and continues to LandingScreen',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final localAccountService = LocalAccountService(store: store);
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

    await tester.ensureVisible(find.text("I'm a Cyclist"));
    await tester.tap(find.text("I'm a Cyclist"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Fill personal info
    final textFields = find.byType(TextField);
    await tester.enterText(textFields.at(0), 'Taylor');
    await tester.enterText(textFields.at(1), 'Swift');
    await tester.enterText(textFields.at(2), 'taylortracks');
    await tester.enterText(textFields.at(3), 'taylor@ridewise.app');
    await tester.enterText(textFields.at(4), '09175550101');
    await tester.tap(textFields.at(5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select Gender'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Woman').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Credentials
    final credFields = find.byType(TextField);
    await tester.enterText(credFields.at(0), 'RiderPass12!');
    await tester.enterText(credFields.at(1), 'RiderPass12!');
    await tester.tap(find.byKey(const Key('credentials_terms_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    // Registration Success -> Face Verification
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.byType(FaceVerificationScreen), findsOneWidget);

    // Cyclist Skip -> NextOnboardingScreen directly
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();
    expect(find.byType(NextOnboardingScreen), findsOneWidget);
    expect(find.byType(ProfessionalRegistrationScreen), findsNothing);

    // Continue to the App -> LandingScreen
    await tester.tap(find.text('Continue to the App'));
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);

    // Log out from LandingScreen -> returns to SignInScreen and preserves account
    await tester.tap(find.byKey(const Key('landing_logout_button')));
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsNothing);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(await localAccountService.getCurrentAccount(), isNull);
    expect(
      await localAccountService.findAccountByEmail('taylor@ridewise.app'),
      isNotNull,
    );
  });

  testWidgets(
      'Bike Fitter full app flow (via Skip and via Submit) continues to LandingScreen',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final localAccountService = LocalAccountService(store: store);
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

    await tester.ensureVisible(find.text("I'm a Bicycle Fitter"));
    await tester.tap(find.text("I'm a Bicycle Fitter"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Fill personal info
    final textFields = find.byType(TextField);
    await tester.enterText(textFields.at(0), 'Jordan');
    await tester.enterText(textFields.at(1), 'Lee');
    await tester.enterText(textFields.at(2), 'jordanfit');
    await tester.enterText(textFields.at(3), 'jordan@fitstudio.app');
    await tester.enterText(textFields.at(4), '09185550199');
    await tester.tap(textFields.at(5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select Gender'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Man').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Credentials
    final credFields = find.byType(TextField);
    await tester.enterText(credFields.at(0), 'FitterPass12!');
    await tester.enterText(credFields.at(1), 'FitterPass12!');
    await tester.tap(find.byKey(const Key('credentials_terms_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    // Registration Success -> Face Verification -> Professional Registration
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfessionalRegistrationScreen), findsOneWidget);

    // Skip Professional Setup -> NextOnboardingScreen -> Continue to the App -> LandingScreen
    await tester.tap(find.byKey(const Key('pro_registration_skip_button')));
    await tester.pumpAndSettle();
    expect(find.byType(NextOnboardingScreen), findsOneWidget);

    await tester.tap(find.text('Continue to the App'));
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);

    // Log out from LandingScreen -> returns to SignInScreen and preserves account
    await tester.tap(find.byKey(const Key('landing_logout_button')));
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsNothing);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(await localAccountService.getCurrentAccount(), isNull);
    expect(
      await localAccountService.findAccountByEmail('jordan@fitstudio.app'),
      isNotNull,
    );
  });

  test('PhilippinePhoneUtils formats, normalizes, and validates PH numbers only',
      () {
    expect(PhilippinePhoneUtils.formatForDisplay('09171234567'), '0917 123 4567');
    expect(PhilippinePhoneUtils.formatForDisplay('0917123'), '0917 123');
    expect(PhilippinePhoneUtils.formatForDisplay('09171'), '0917 1');
    expect(PhilippinePhoneUtils.formatForDisplay('0917'), '0917');
    expect(
      PhilippinePhoneUtils.normalizeForStorage('0917 123 4567'),
      '09171234567',
    );
    expect(
      PhilippinePhoneUtils.normalizeForStorage('0917123456789'),
      '09171234567',
    );

    expect(PhilippinePhoneUtils.validate('0917 123 4567'), isNull);
    expect(PhilippinePhoneUtils.validate('09171234567'), isNull);
    expect(PhilippinePhoneUtils.validate(''), 'Mobile number is required');
    expect(
      PhilippinePhoneUtils.validate('0917 123 456'),
      'Mobile number must be 11 digits (09XX XXX XXXX)',
    );
    expect(
      PhilippinePhoneUtils.validate('0817 123 4567'),
      'Mobile number must start with 09',
    );
    expect(
      PhilippinePhoneUtils.validate('+639171234567'),
      'Enter a valid Philippine mobile number (09XX XXX XXXX)',
    );
  });

  test('PhilippineMobileNumberFormatter handles typing, pasting, editing, and backspacing',
      () {
    const formatter = PhilippineMobileNumberFormatter();

    // Typing sequentially inserts spaces after 4th and 7th digits and caps at 11
    var value = TextEditingValue.empty;
    for (final ch in '0917123456789'.split('')) {
      final nextText = value.text + ch;
      value = formatter.formatEditUpdate(
        value,
        TextEditingValue(
          text: nextText,
          selection: TextSelection.collapsed(offset: nextText.length),
        ),
      );
    }
    expect(value.text, '0917 123 4567');
    expect(value.selection.baseOffset, 13);

    // Pasting formatted or non-numeric characters strips non-digits & caps at 11
    final pasted = formatter.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(
        text: '0917-123-456789',
        selection: TextSelection.collapsed(offset: 15),
      ),
    );
    expect(pasted.text, '0917 123 4567');
    expect(pasted.selection.baseOffset, 13);

    // Backspacing right after the first space deletes the 4th digit cleanly
    final backspacedSpace = formatter.formatEditUpdate(
      const TextEditingValue(
        text: '0917 123 4567',
        selection: TextSelection.collapsed(offset: 5),
      ),
      const TextEditingValue(
        text: '0917123 4567',
        selection: TextSelection.collapsed(offset: 4),
      ),
    );
    expect(backspacedSpace.text, '0911 234 567');
    expect(backspacedSpace.selection.baseOffset, 3);
  });

  testWidgets(
      'PersonalInfoScreen formats PH mobile number, rejects invalid/international input, and stores 11 unspaced digits for Cyclist and Fitter',
      (WidgetTester tester) async {
    for (final role in [AccountRole.cyclist, AccountRole.fitter]) {
      final registrationData = RegistrationData()..setRole(role);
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
      final phoneField = tester.widget<TextField>(textFields.at(4));
      expect(phoneField.keyboardType, TextInputType.phone);
      expect(find.text('0917 123 4567'), findsOneWidget);

      await tester.enterText(textFields.at(0), 'Juan');
      await tester.enterText(textFields.at(1), 'Dela Cruz');
      await tester.enterText(textFields.at(2), 'juandelacruz');
      await tester.enterText(textFields.at(3), 'juan@ridewise.ph');

      // Incomplete number fails validation
      await tester.enterText(textFields.at(4), '0917123');
      await tester.tap(textFields.at(5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select Gender'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Man').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(continued, isFalse);
      expect(
        find.text('Mobile number must be 11 digits (09XX XXX XXXX)'),
        findsOneWidget,
      );

      // +63 international format is stripped to digits starting with 63 and rejected
      await tester.enterText(textFields.at(4), '+639171234567');
      await tester.pumpAndSettle();
      expect(find.text('6391 712 3456'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(continued, isFalse);
      expect(find.text('Mobile number must start with 09'), findsOneWidget);

      // Valid 11-digit PH mobile number displays with spaces and stores without spaces
      await tester.enterText(textFields.at(4), '09171234567');
      await tester.pumpAndSettle();
      expect(find.text('0917 123 4567'), findsOneWidget);
      expect(registrationData.mobileNumber, '09171234567');
      expect(registrationData.toPayload()['mobileNumber'], '09171234567');

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(continued, isTrue);
    }
  });

  testWidgets(
      'PersonalInfoScreen navigates directly to document selection without ID type dropdown and defaults Gender to Select Gender',
      (WidgetTester tester) async {
    final registrationData = RegistrationData();

    await tester.pumpWidget(
      MaterialApp(
        home: PersonalInfoScreen(
          registrationData: registrationData,
        ),
      ),
    );

    // Default Gender placeholder is Select Gender; existing options remain unchanged
    expect(find.text('Select Gender'), findsOneWidget);
    expect(
      RegistrationData.genderOptions,
      const ['Woman', 'Man', 'Non-binary', 'Prefer not to say'],
    );

    // Clicking Scan ID goes directly to IdSelectionScreen with no ID type dropdown
    await tester.tap(find.text('Scan ID to Autofill Information'));
    await tester.pumpAndSettle();

    expect(find.byType(IdSelectionScreen), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(find.text('National identity card'), findsNothing);
    expect(find.text('Upload from Gallery'), findsOneWidget);
    expect(find.text('Capture Document'), findsOneWidget);
  });

  test('OcrService automatically detects supported Philippine IDs and handles uncertain gender safely',
      () {
    final ocr = OcrService.instance;

    // UMID
    final umid = ocr.extractFieldsFromText(
      'REPUBLIC OF THE PHILIPPINES\n'
      'UNIFIED MULTI-PURPOSE ID\n'
      'SURNAME\nDELA CRUZ\n'
      'FIRST NAME\nJUAN\n'
      'DATE OF BIRTH\n1995/05/10\n'
      'SEX\nM',
    );
    expect(ocr.detectIdType(umid.rawText!), IdDocumentType.umid);
    expect(umid.firstName, 'Juan');
    expect(umid.lastName, 'Dela Cruz');
    expect(umid.dateOfBirth, DateTime(1995, 5, 10));
    expect(umid.gender, 'Man');

    // PRC
    final prc = ocr.extractFieldsFromText(
      'REPUBLIC OF THE PHILIPPINES\n'
      'PROFESSIONAL REGULATION COMMISSION\n'
      'MARIA CLARA SANTOS\n'
      'DATE OF BIRTH\n15 JUN 1997',
    );
    expect(ocr.detectIdType(prc.rawText!), IdDocumentType.prc);
    expect(prc.firstName, 'Maria');
    expect(prc.lastName, 'Santos');
    expect(prc.dateOfBirth, DateTime(1997, 6, 15));
    expect(prc.gender, isNull);

    // Postal ID
    final postal = ocr.extractFieldsFromText(
      'PHILIPPINE POSTAL CORPORATION\n'
      'POSTAL ID\n'
      'NAME: ANA REYES\n'
      'BIRTHDATE: 12/03/1992\n'
      'SEX: FEMALE',
    );
    expect(ocr.detectIdType(postal.rawText!), IdDocumentType.postal);
    expect(postal.firstName, 'Ana');
    expect(postal.lastName, 'Reyes');
    expect(postal.dateOfBirth, DateTime(1992, 3, 12));
    expect(postal.gender, 'Woman');

    // Voter's ID
    final voters = ocr.extractFieldsFromText(
      'COMMISSION ON ELECTIONS\n'
      'NAME\nRIZAL, JOSE P\n'
      'DATE OF BIRTH\n19-06-1990\n'
      'SEX\nMALE',
    );
    expect(ocr.detectIdType(voters.rawText!), IdDocumentType.voters);
    expect(voters.firstName, 'Jose');
    expect(voters.lastName, 'Rizal');
    expect(voters.dateOfBirth, DateTime(1990, 6, 19));
    expect(voters.gender, 'Man');

    // TIN ID
    final tin = ocr.extractFieldsFromText(
      'BUREAU OF INTERNAL REVENUE\n'
      'TIN: 123-456-789\n'
      'LUNA, ANTONIO\n'
      'DATE OF BIRTH\n1988-10-29',
    );
    expect(ocr.detectIdType(tin.rawText!), IdDocumentType.tin);
    expect(tin.firstName, 'Antonio');
    expect(tin.lastName, 'Luna');
    expect(tin.dateOfBirth, DateTime(1988, 10, 29));
    expect(tin.gender, isNull);

    // Uncertain gender (both Male and Female labels present) must yield null
    final uncertain = ocr.extractFieldsFromText(
      'UNIFIED MULTI-PURPOSE ID\n'
      'SURNAME\nTEST\n'
      'SEX\nMALE / FEMALE',
    );
    expect(uncertain.gender, isNull);
  });

  test('FaceComparisonEngine matches similar facial patterns and rejects distinct faces',
      () {
    img.Image buildSyntheticFace({
      required bool invertedFeatures,
      double brightnessShift = 0,
    }) {
      final image = img.Image(width: 120, height: 120);
      for (var y = 0; y < 120; y++) {
        for (var x = 0; x < 120; x++) {
          final dx = (x - 60) / 36.0;
          final dy = (y - 60) / 44.0;
          final oval = dx * dx + dy * dy;
          double lum = oval <= 1.0 ? 185.0 : 90.0;

          // Eyes
          final leftEye = math.pow(x - 45, 2) + math.pow(y - 48, 2);
          final rightEye = math.pow(x - 75, 2) + math.pow(y - 48, 2);
          if (leftEye < 20 || rightEye < 20) {
            lum = invertedFeatures ? 245.0 : 45.0;
          }

          // Nose bridge & tip
          if ((x - 60).abs() <= (invertedFeatures ? 6 : 2) &&
              y >= 50 &&
              y <= 72) {
            lum = invertedFeatures ? 60.0 : 215.0;
          }

          // Mouth
          if ((x - 60).abs() <= 14 && (y - 84).abs() <= 2) {
            lum = invertedFeatures ? 235.0 : 70.0;
          }

          final v = (lum + brightnessShift).round().clamp(0, 255);
          image.setPixelRgb(x, y, v, v, v);
        }
      }
      return image;
    }

    final idSig = FaceComparisonEngine.extractSignatureFromImage(
      image: buildSyntheticFace(invertedFeatures: false),
      boundingBox: const Rect.fromLTWH(20, 16, 80, 88),
      leftEye: const Offset(75, 48),
      rightEye: const Offset(45, 48),
      noseBase: const Offset(60, 68),
      leftMouth: const Offset(72, 84),
      rightMouth: const Offset(48, 84),
    );
    final samePersonSig = FaceComparisonEngine.extractSignatureFromImage(
      image: buildSyntheticFace(invertedFeatures: false, brightnessShift: 18),
      boundingBox: const Rect.fromLTWH(20, 16, 80, 88),
      leftEye: const Offset(75, 48),
      rightEye: const Offset(45, 48),
      noseBase: const Offset(60, 68),
      leftMouth: const Offset(72, 84),
      rightMouth: const Offset(48, 84),
    );
    final differentPersonSig = FaceComparisonEngine.extractSignatureFromImage(
      image: buildSyntheticFace(invertedFeatures: true),
      boundingBox: const Rect.fromLTWH(20, 16, 80, 88),
      leftEye: const Offset(75, 48),
      rightEye: const Offset(45, 48),
      noseBase: const Offset(60, 76),
      leftMouth: const Offset(68, 92),
      rightMouth: const Offset(52, 92),
    );

    expect(idSig, isNotNull);
    expect(samePersonSig, isNotNull);
    expect(differentPersonSig, isNotNull);

    final matchResult = FaceComparisonEngine.compare(
      idSignature: idSig!,
      liveSignature: samePersonSig!,
    );
    expect(matchResult.isMatch, isTrue);
    expect(matchResult.similarityScore, greaterThanOrEqualTo(0.58));

    final mismatchResult = FaceComparisonEngine.compare(
      idSignature: idSig,
      liveSignature: differentPersonSig!,
    );
    expect(mismatchResult.isMatch, isFalse);
    expect(mismatchResult.statusLabel, 'Verification Failed');
  });

  testWidgets(
      'FaceVerificationScreen requires ID photo first, allows Capture/Retake ID Photo, and displays real comparison result',
      (WidgetTester tester) async {
    final account = LocalAccount(
      id: 'fv-1',
      accountType: AccountRole.cyclist,
      firstName: 'Alex',
      lastName: 'Morgan',
      username: 'alexfv',
      email: 'alex.fv@ridewise.app',
      mobileNumber: '09171234567',
      dateOfBirth: DateTime(1995, 5, 10),
      gender: 'Woman',
      createdAt: DateTime(2026, 1, 1),
    );
    final fakeService = _FakeFaceVerificationService();
    var liveLaunchCount = 0;
    var verifiedAdvanced = false;
    var captureAttempt = 0;
    var verificationAttempt = 0;

    final dummySignature = FaceSignature(
      alignedPatch: Float64List(64 * 64),
      patchSize: 64,
      landmarkRatios: const [0.42, 0.02],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: FaceVerificationScreen(
          account: account,
          faceVerificationService: fakeService,
          onSkip: () {},
          onVerified: () => verifiedAdvanced = true,
          idPhotoCaptureLauncher: (_, __) async {
            captureAttempt++;
            return IdFaceCaptureResult.success(
              croppedFaceFile: File('/tmp/fake_id_face_$captureAttempt.jpg'),
              signature: dummySignature,
            );
          },
          liveFaceVerificationLauncher: (_, __, ___) async {
            liveLaunchCount++;
            verificationAttempt++;
            if (verificationAttempt == 1) {
              return const FaceVerificationResult(
                isMatch: false,
                similarityScore: 0.34,
                statusLabel: 'Verification Failed',
                message: 'Live face did not match ID photo.',
              );
            }
            return const FaceVerificationResult(
              isMatch: true,
              similarityScore: 0.87,
              statusLabel: 'Identity Verified',
              message: 'Live face matched ID photo.',
            );
          },
        ),
      ),
    );

    // Capture ID Photo button is rendered alongside Start Face Verification
    expect(find.text('Capture ID Photo'), findsOneWidget);
    expect(find.text('Start Face Verification'), findsOneWidget);
    expect(find.text('Skip for Now'), findsOneWidget);

    // Tapping Start Face Verification without ID photo blocks verification
    await tester.tap(find.byKey(const Key('start_face_verification_button')));
    await tester.pumpAndSettle();
    expect(liveLaunchCount, 0);
    expect(
      find.byKey(const Key('face_verification_warning_banner')),
      findsOneWidget,
    );
    expect(
      find.text(
        'Please capture your ID photo first before starting face verification.',
      ),
      findsWidgets,
    );

    // Capture ID photo -> updates state to ready for verification (NOT verified yet)
    await tester.tap(find.byKey(const Key('capture_id_photo_button')));
    await tester.pumpAndSettle();
    expect(captureAttempt, 1);
    expect(find.text('ID PHOTO CAPTURED'), findsOneWidget);
    expect(find.text('Retake ID Photo'), findsOneWidget);
    expect(find.text('IDENTITY VERIFIED'), findsNothing);
    expect(verifiedAdvanced, isFalse);

    // Retake ID photo -> cleans up previous temporary file
    await tester.tap(find.byKey(const Key('capture_id_photo_button')));
    await tester.pumpAndSettle();
    expect(captureAttempt, 2);
    expect(fakeService.clearedPaths, contains('/tmp/fake_id_face_1.jpg'));

    // First live verification attempt fails comparison
    await tester.tap(find.byKey(const Key('start_face_verification_button')));
    await tester.pumpAndSettle();
    expect(liveLaunchCount, 1);
    expect(find.text('NOT MATCHED'), findsOneWidget);
    expect(find.textContaining('Verification Failed · 34%'), findsOneWidget);
    expect(verifiedAdvanced, isFalse);

    // Second live verification attempt succeeds -> shows Identity Verified and Continue
    await tester.tap(find.byKey(const Key('start_face_verification_button')));
    await tester.pumpAndSettle();
    expect(liveLaunchCount, 2);
    expect(find.text('IDENTITY VERIFIED'), findsOneWidget);
    expect(find.textContaining('Identity Verified · 87%'), findsOneWidget);

    await tester.tap(find.byKey(const Key('face_verification_continue_button')));
    await tester.pumpAndSettle();
    expect(verifiedAdvanced, isTrue);
    expect(fakeService.clearedPaths, contains('/tmp/fake_id_face_2.jpg'));
  });

  test('Pbkdf2PasswordHasher uses unique salts, 100k default iterations, and constant-time verify',
      () {
    final hasher = Pbkdf2PasswordHasher();
    expect(hasher.iterations, 100000);

    final hash1 = hasher.hash('RiderPass12!');
    final hash2 = hasher.hash('RiderPass12!');

    expect(hash1, startsWith('pbkdf2_sha256\$100000\$'));
    expect(hash2, startsWith('pbkdf2_sha256\$100000\$'));
    expect(hash1, isNot(equals(hash2)));
    expect(hash1.contains('RiderPass12!'), isFalse);

    expect(hasher.verify('RiderPass12!', hash1), isTrue);
    expect(hasher.verify('RiderPass12!', hash2), isTrue);
    expect(hasher.verify('WrongPass12!', hash1), isFalse);
    expect(hasher.verify('', hash1), isFalse);

    // Tampered or malformed hashes fail safely
    expect(hasher.verify('RiderPass12!', ''), isFalse);
    expect(hasher.verify('RiderPass12!', 'md5\$abc\$def'), isFalse);
    expect(hasher.verify('RiderPass12!', 'pbkdf2_sha256\$0\$aa\$bb'), isFalse);
    expect(
      hasher.verify('RiderPass12!', '${hash1.substring(0, hash1.length - 2)}AA'),
      isFalse,
    );

    // Multi-block derivation produces exact requested key length deterministically
    final derivedA = Pbkdf2PasswordHasher.pbkdf2HmacSha256(
      passwordBytes: 'secret'.codeUnits,
      salt: 'unique_salt'.codeUnits,
      iterations: 1000,
      keyLength: 40,
    );
    final derivedB = Pbkdf2PasswordHasher.pbkdf2HmacSha256(
      passwordBytes: 'secret'.codeUnits,
      salt: 'unique_salt'.codeUnits,
      iterations: 1000,
      keyLength: 40,
    );
    final derivedDifferentSalt = Pbkdf2PasswordHasher.pbkdf2HmacSha256(
      passwordBytes: 'secret'.codeUnits,
      salt: 'other_salt'.codeUnits,
      iterations: 1000,
      keyLength: 40,
    );
    expect(derivedA.length, 40);
    expect(derivedA, orderedEquals(derivedB));
    expect(derivedA, isNot(orderedEquals(derivedDifferentSalt)));
  });

  test('LocalAccountService separates accounts, credentials, and sessions with normalized email deduplication',
      () async {
    final store = InMemoryLocalAccountStore();
    final service = LocalAccountService(
      store: store,
      passwordHasher: Pbkdf2PasswordHasher(iterations: 10000),
    );

    final cyclist = await service.registerAccount(
      _buildValidRegistrationData(
        role: AccountRole.cyclist,
        username: 'cyclist_one',
        email: 'Rider.One@Example.com',
      ),
    );
    final fitter = await service.registerAccount(
      _buildValidRegistrationData(
        role: AccountRole.fitter,
        username: 'fitter_one',
        email: 'Fitter.One@Example.com',
        mobileNumber: '0918 555 0199',
      ),
    );

    expect(cyclist.id, isNot(equals(fitter.id)));
    expect(store.rawEntries.containsKey('ridewise_registered_accounts_v1'), isTrue);
    expect(store.rawEntries.containsKey('ridewise_account_credentials_v1'), isTrue);
    expect(store.rawEntries.containsKey('ridewise_auth_session_v1'), isTrue);

    final accountsJson = store.rawEntries['ridewise_registered_accounts_v1']!;
    expect(accountsJson.contains('passwordHash'), isFalse);
    expect(accountsJson.contains('RiderPass12!'), isFalse);

    final credentialsJson = store.rawEntries['ridewise_account_credentials_v1']!;
    expect(credentialsJson.contains('RiderPass12!'), isFalse);
    expect(credentialsJson.contains('pbkdf2_sha256\$'), isTrue);

    // Normalized email duplicate check rejects whitespace/case variants
    expect(
      () => service.registerAccount(
        _buildValidRegistrationData(
          username: 'another_user',
          email: '  rider.one@example.com  ',
          mobileNumber: '0919 888 7777',
        ),
      ),
      throwsA(isA<DuplicateAccountException>()),
    );

    final found = await service.findAccountByEmail('  RIDER.ONE@example.com ');
    expect(found?.id, cyclist.id);
  });

  test('LocalAuthService verifies credentials, isolates Cyclist & Fitter accounts, and enforces session expiry',
      () async {
    var currentTime = DateTime(2026, 6, 1, 9, 0);
    final store = InMemoryLocalAccountStore();
    final accountService = LocalAccountService(
      store: store,
      passwordHasher: Pbkdf2PasswordHasher(iterations: 10000),
      clock: () => currentTime,
    );
    final authService = LocalAuthService(localAccountService: accountService);

    final cyclist = await accountService.registerAccount(
      _buildValidRegistrationData(
        role: AccountRole.cyclist,
        username: 'cyclist_auth',
        email: 'cyclist.auth@ridewise.app',
      ),
    );
    final fitter = await accountService.registerAccount(
      RegistrationData()
        ..setRole(AccountRole.fitter)
        ..updatePersonalInfo(
          firstName: 'Sam',
          lastName: 'Fitter',
          username: 'fitter_auth',
          email: 'fitter.auth@ridewise.app',
          mobileNumber: '09185550100',
          dateOfBirth: DateTime(1990, 2, 14),
          gender: 'Man',
        )
        ..updateCredentials(
          password: 'FitterSecret1!',
          confirmPassword: 'FitterSecret1!',
          acceptedTerms: true,
        ),
    );
    await authService.signOut();

    // Validation & rejection checks
    expect((await authService.signIn(email: '', password: 'x')).success, isFalse);
    expect(
      (await authService.signIn(email: 'not-an-email', password: 'x')).success,
      isFalse,
    );
    expect(
      (await authService.signIn(
        email: 'cyclist.auth@ridewise.app',
        password: '',
      )).success,
      isFalse,
    );
    expect(
      (await authService.signIn(
        email: 'missing@ridewise.app',
        password: 'RiderPass12!',
      )).success,
      isFalse,
    );
    expect(
      (await authService.signIn(
        email: 'cyclist.auth@ridewise.app',
        password: 'WrongPassword1!',
      )).success,
      isFalse,
    );

    // Valid Cyclist login loads Cyclist profile & session (7d default)
    final cyclistLogin = await authService.signIn(
      email: '  CYCLIST.AUTH@ridewise.app ',
      password: 'RiderPass12!',
      rememberMe: false,
    );
    expect(cyclistLogin.success, isTrue);
    expect(cyclistLogin.account?.id, cyclist.id);
    expect(cyclistLogin.account?.accountType, AccountRole.cyclist);
    expect(
      cyclistLogin.session?.expiresAt,
      currentTime.add(LocalAccountService.defaultSessionDuration),
    );

    // Valid Fitter login loads Fitter profile & rememberMe session (30d)
    final fitterLogin = await authService.signIn(
      email: 'fitter.auth@ridewise.app',
      password: 'FitterSecret1!',
      rememberMe: true,
    );
    expect(fitterLogin.success, isTrue);
    expect(fitterLogin.account?.id, fitter.id);
    expect(fitterLogin.account?.accountType, AccountRole.fitter);
    expect(
      fitterLogin.session?.expiresAt,
      currentTime.add(LocalAccountService.rememberMeSessionDuration),
    );
    expect((await authService.restoreAuthenticatedAccount())?.id, fitter.id);

    // Advance clock past 30 days -> session expires and clears automatically
    currentTime = currentTime.add(const Duration(days: 31));
    expect(await authService.getActiveSession(), isNull);
    expect(await authService.restoreAuthenticatedAccount(), isNull);
  });

  test('LocalAuthService password recovery enforces expiry, attempt lockout, hashed codes, session invalidation, and storage failure checks',
      () async {
    var currentTime = DateTime(2026, 6, 1, 10, 0);
    final failingStore = _FailingWriteStore();
    final accountService = LocalAccountService(
      store: failingStore,
      passwordHasher: Pbkdf2PasswordHasher(iterations: 10000),
      clock: () => currentTime,
    );
    final authService = LocalAuthService(localAccountService: accountService);

    final registered = await accountService.registerAccount(
      _buildValidRegistrationData(
        role: AccountRole.cyclist,
        username: 'recovery_rider',
        email: 'recover@ridewise.app',
      ),
    );
    final initialSession = await authService.getActiveSession();
    expect(initialSession, isNotNull);

    // Unregistered email cannot start recovery
    final missingRecovery = await authService.startLocalPasswordRecovery(
      email: 'nobody@ridewise.app',
    );
    expect(missingRecovery.success, isFalse);

    // Start recovery -> code generated and stored ONLY as hash
    final challengeResult = await authService.startLocalPasswordRecovery(
      email: 'RECOVER@ridewise.app',
    );
    expect(challengeResult.success, isTrue);
    final code1 = challengeResult.developmentRecoveryCode!;
    expect(code1.length, 6);
    expect(
      failingStore.rawEntries['ridewise_recovery_challenges_v1']!.contains(code1),
      isFalse,
    );

    // Expiry enforcement
    currentTime = currentTime.add(const Duration(minutes: 6));
    final expiredVerify = await authService.verifyRecoveryCode(
      email: 'recover@ridewise.app',
      code: code1,
    );
    expect(expiredVerify.success, isFalse);
    expect(expiredVerify.isExpired, isTrue);

    // Regenerate fresh challenge and test attempt lockout (5 wrong attempts)
    final challenge2 = await authService.startLocalPasswordRecovery(
      email: 'recover@ridewise.app',
    );
    final code2 = challenge2.developmentRecoveryCode!;
    for (var attempt = 1; attempt <= 5; attempt++) {
      final wrong = await authService.verifyRecoveryCode(
        email: 'recover@ridewise.app',
        code: code2 == '000000' ? '999999' : '000000',
      );
      expect(wrong.success, isFalse);
      if (attempt < 5) {
        expect(wrong.isLockedOut, isFalse);
        expect(wrong.remainingAttempts, 5 - attempt);
      } else {
        expect(wrong.isLockedOut, isTrue);
        expect(wrong.remainingAttempts, 0);
      }
    }

    // Even the real code is rejected after lockout
    final postLockout = await authService.verifyRecoveryCode(
      email: 'recover@ridewise.app',
      code: code2,
    );
    expect(postLockout.success, isFalse);
    expect(postLockout.isLockedOut, isTrue);

    // Generate third challenge and verify cleanly
    final challenge3 = await authService.startLocalPasswordRecovery(
      email: 'recover@ridewise.app',
    );
    final code3 = challenge3.developmentRecoveryCode!;
    final verified = await authService.verifyRecoveryCode(
      email: 'recover@ridewise.app',
      code: code3,
    );
    expect(verified.success, isTrue);

    // Simulate credential write failure -> resetPassword MUST fail, not report success
    failingStore.failWriteKeys.add('ridewise_account_credentials_v1');
    final failedReset = await authService.resetPassword(
      email: 'recover@ridewise.app',
      newPassword: 'NewSecurePass1!',
      confirmPassword: 'NewSecurePass1!',
    );
    expect(failedReset.success, isFalse);
    failingStore.failWriteKeys.clear();

    // Perform actual reset -> succeeds, invalidates existing session, preserves profile
    final succeededReset = await authService.resetPassword(
      email: 'recover@ridewise.app',
      newPassword: 'NewSecurePass1!',
      confirmPassword: 'NewSecurePass1!',
    );
    expect(succeededReset.success, isTrue);
    expect(await authService.getActiveSession(), isNull);

    // Old password rejected; new password accepted; profile intact
    expect(
      (await authService.signIn(
        email: 'recover@ridewise.app',
        password: 'RiderPass12!',
      )).success,
      isFalse,
    );
    final newLogin = await authService.signIn(
      email: 'recover@ridewise.app',
      password: 'NewSecurePass1!',
    );
    expect(newLogin.success, isTrue);
    expect(newLogin.account?.id, registered.id);
    expect(newLogin.account?.firstName, registered.firstName);
    expect(newLogin.account?.lastName, registered.lastName);
    expect(newLogin.account?.username, registered.username);
    expect(newLogin.account?.mobileNumber, registered.mobileNumber);
    expect(newLogin.account?.accountType, AccountRole.cyclist);
  });

  testWidgets(
      'RideWiseApp persists sessions across restarts, isolates Cyclist vs Fitter dashboards, and enforces SignIn validation',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final hasher = Pbkdf2PasswordHasher(iterations: 10000);

    LocalAccountService createAccountService() =>
        LocalAccountService(store: store, passwordHasher: hasher);

    // 1. Register a Cyclist through the UI
    await tester.pumpWidget(
      RideWiseApp(localAccountService: createAccountService()),
    );
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text("I'm a Cyclist"));
    await tester.tap(find.text("I'm a Cyclist"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    final cyclistPersonalFields = find.byType(TextField);
    await tester.enterText(cyclistPersonalFields.at(0), 'Clara');
    await tester.enterText(cyclistPersonalFields.at(1), 'Reyes');
    await tester.enterText(cyclistPersonalFields.at(2), 'clararides');
    await tester.enterText(cyclistPersonalFields.at(3), 'clara@ridewise.app');
    await tester.enterText(cyclistPersonalFields.at(4), '09171112233');
    await tester.tap(cyclistPersonalFields.at(5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select Gender'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Woman').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    final cyclistCredFields = find.byType(TextField);
    await tester.enterText(cyclistCredFields.at(0), 'ClaraPass12!');
    await tester.enterText(cyclistCredFields.at(1), 'ClaraPass12!');
    await tester.tap(find.byKey(const Key('credentials_terms_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue to the App'));
    await tester.pumpAndSettle();

    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('CYCLIST'), findsNothing);
    expect(find.text('CYCLIST READY'), findsNothing);
    expect(find.text('Welcome,\nClara Reyes'), findsOneWidget);
    expect(find.text('Create or build a bike'), findsOneWidget);

    // 2. Simulate app restart with active session -> restores Cyclist LandingScreen
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      RideWiseApp(localAccountService: createAccountService()),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('Welcome,\nClara Reyes'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('CYCLIST'), findsNothing);

    // 3. Log out -> navigates to SignInScreen; restart opens SignInScreen (not Landing)
    await tester.tap(find.byKey(const Key('landing_logout_button')));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      RideWiseApp(localAccountService: createAccountService()),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(LandingScreen), findsNothing);

    // 4. Register a second account (Bicycle Fitter) from SignInScreen
    await tester.tap(find.byKey(const Key('sign_in_create_account_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text("I'm a Bicycle Fitter"));
    await tester.tap(find.text("I'm a Bicycle Fitter"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    final fitterPersonalFields = find.byType(TextField);
    await tester.enterText(fitterPersonalFields.at(0), 'Marco');
    await tester.enterText(fitterPersonalFields.at(1), 'Vega');
    await tester.enterText(fitterPersonalFields.at(2), 'marcovega');
    await tester.enterText(fitterPersonalFields.at(3), 'marco@fitlab.app');
    await tester.enterText(fitterPersonalFields.at(4), '09182223344');
    await tester.tap(fitterPersonalFields.at(5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select Gender'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Man').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    final fitterCredFields = find.byType(TextField);
    await tester.enterText(fitterCredFields.at(0), 'MarcoFit123!');
    await tester.enterText(fitterCredFields.at(1), 'MarcoFit123!');
    await tester.tap(find.byKey(const Key('credentials_terms_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();

    // Fill studio details (1 of 2) then skip or complete
    await tester.enterText(
      find.byKey(const Key('pro_display_name_field')),
      'Marco Vega · Master Fitter',
    );
    await tester.enterText(
      find.byKey(const Key('pro_shop_name_field')),
      'Vega Biomechanics Lab',
    );
    await tester.enterText(
      find.byKey(const Key('pro_business_address_field')),
      '42 Ayala Ave, Makati',
    );
    await tester.tap(find.byKey(const Key('pro_registration_continue_button')));
    await tester.pumpAndSettle();

    // Submit minimal professional details (2 of 2)
    await tester.tap(find.byKey(const Key('pro_submit_for_review_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pro_explore_app_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue to the App'));
    await tester.pumpAndSettle();

    // Fitter dashboard is distinct from Cyclist dashboard
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('BICYCLE FITTER'), findsNothing);
    expect(find.text('FITTER READY'), findsNothing);
    expect(find.text('Welcome,\nMarco Vega · Master Fitter'), findsOneWidget);
    expect(find.text('Manage fitting practice'), findsOneWidget);
    expect(find.text('Create or build a bike'), findsNothing);

    // 5. Log out -> test wrong password, unregistered email, then Cyclist login
    await tester.tap(find.byKey(const Key('landing_logout_button')));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_email_field')),
        matching: find.byType(TextField),
      ),
      'unknown@ridewise.app',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_password_field')),
        matching: find.byType(TextField),
      ),
      'ClaraPass12!',
    );
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sign_in_error_banner')), findsOneWidget);
    expect(find.byType(LandingScreen), findsNothing);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_email_field')),
        matching: find.byType(TextField),
      ),
      'clara@ridewise.app',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_password_field')),
        matching: find.byType(TextField),
      ),
      'WrongPass99!',
    );
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sign_in_error_banner')), findsOneWidget);
    expect(find.byType(LandingScreen), findsNothing);

    // Sign in as Cyclist -> loads Cyclist dashboard cleanly without Fitter data
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_password_field')),
        matching: find.byType(TextField),
      ),
      'ClaraPass12!',
    );
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('YOUR NEXT CHAPTER'), findsOneWidget);
    expect(find.byKey(const Key('landing_dashboard_role_tag')), findsNothing);
    expect(find.text('CYCLIST'), findsNothing);
    expect(find.text('Welcome back,\nClara Reyes'), findsOneWidget);
    expect(find.text('Create or build a bike'), findsOneWidget);
    expect(find.text('Manage fitting practice'), findsNothing);
  });

  testWidgets(
      'ForgotPasswordScreen completes local recovery, rejects old password, accepts new password, and preserves account data',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final accountService = LocalAccountService(
      store: store,
      passwordHasher: Pbkdf2PasswordHasher(iterations: 10000),
    );
    await accountService.registerAccount(
      _buildValidRegistrationData(
        role: AccountRole.cyclist,
        username: 'alex_recovery',
        email: 'alex.recovery@ridewise.app',
      ),
    );
    await accountService.clearSession();

    await tester.pumpWidget(
      RideWiseApp(localAccountService: accountService),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('sign_in_forgot_password_button')));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);

    // Invalid email & unregistered email errors
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_email_field')),
        matching: find.byType(TextField),
      ),
      'invalid-email',
    );
    await tester.tap(find.byKey(const Key('forgot_identify_button')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_email_field')),
        matching: find.byType(TextField),
      ),
      'notregistered@ridewise.app',
    );
    await tester.tap(find.byKey(const Key('forgot_identify_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot_error_banner')), findsOneWidget);

    // Valid registered email -> proceeds to development-only local recovery
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_email_field')),
        matching: find.byType(TextField),
      ),
      'ALEX.RECOVERY@ridewise.app',
    );
    await tester.tap(find.byKey(const Key('forgot_identify_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('forgot_dev_disclaimer_card')), findsOneWidget);
    expect(find.textContaining('No email or OTP was sent'), findsOneWidget);
    expect(
      find.textContaining('does not verify ownership of the email address'),
      findsOneWidget,
    );

    final generatedCodeWidget = tester.widget<SelectableText>(
      find.byKey(const Key('forgot_generated_code_text')),
    );
    final generatedCode = generatedCodeWidget.data!;
    expect(generatedCode.length, 6);

    // Plaintext code is NOT persisted in storage
    expect(
      store.rawEntries.values.join(' ').contains(generatedCode),
      isFalse,
    );

    // Wrong code decrements remaining attempts
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_code_field')),
        matching: find.byType(TextField),
      ),
      generatedCode == '111111' ? '222222' : '111111',
    );
    await tester.tap(find.byKey(const Key('forgot_verify_code_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot_error_banner')), findsOneWidget);
    expect(find.textContaining('4 attempts remaining'), findsOneWidget);

    // Enter valid generated code -> New Password step
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_code_field')),
        matching: find.byType(TextField),
      ),
      generatedCode,
    );
    await tester.tap(find.byKey(const Key('forgot_verify_code_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('forgot_new_password_field')), findsOneWidget);

    // Empty / weak / mismatched password validation
    await tester.tap(find.byKey(const Key('forgot_reset_password_button')));
    await tester.pumpAndSettle();
    expect(find.text('Password is required'), findsOneWidget);
    expect(find.text('Please confirm your password'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_new_password_field')),
        matching: find.byType(TextField),
      ),
      'UpdatedPass99!',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_confirm_password_field')),
        matching: find.byType(TextField),
      ),
      'Mismatch99!',
    );
    await tester.tap(find.byKey(const Key('forgot_reset_password_button')));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match'), findsOneWidget);

    // Matching valid password -> completes reset
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_confirm_password_field')),
        matching: find.byType(TextField),
      ),
      'UpdatedPass99!',
    );
    await tester.tap(find.byKey(const Key('forgot_reset_password_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot_success_view')), findsOneWidget);

    // Return to SignInScreen
    await tester.tap(find.byKey(const Key('forgot_back_to_signin_button')));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byKey(const Key('sign_in_status_banner')), findsOneWidget);

    // Old password rejected
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_password_field')),
        matching: find.byType(TextField),
      ),
      'RiderPass12!',
    );
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sign_in_error_banner')), findsOneWidget);
    expect(find.byType(LandingScreen), findsNothing);

    // New password logs in and preserves original profile
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sign_in_password_field')),
        matching: find.byType(TextField),
      ),
      'UpdatedPass99!',
    );
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.text('Welcome back,\nAlex Morgan'), findsOneWidget);
  });

  testWidgets(
      'ForgotPasswordScreen displays error and avoids success view when local credential save fails',
      (WidgetTester tester) async {
    final store = _FailingWriteStore();
    final accountService = LocalAccountService(
      store: store,
      passwordHasher: Pbkdf2PasswordHasher(iterations: 10000),
    );
    await accountService.registerAccount(
      _buildValidRegistrationData(
        username: 'fail_save_user',
        email: 'failsave@ridewise.app',
      ),
    );
    await accountService.clearSession();
    final authService = LocalAuthService(localAccountService: accountService);

    await tester.pumpWidget(
      MaterialApp(
        home: ForgotPasswordScreen(authService: authService),
      ),
    );

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_email_field')),
        matching: find.byType(TextField),
      ),
      'failsave@ridewise.app',
    );
    await tester.tap(find.byKey(const Key('forgot_identify_button')));
    await tester.pumpAndSettle();

    final code = tester
        .widget<SelectableText>(
          find.byKey(const Key('forgot_generated_code_text')),
        )
        .data!;
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_code_field')),
        matching: find.byType(TextField),
      ),
      code,
    );
    await tester.tap(find.byKey(const Key('forgot_verify_code_button')));
    await tester.pumpAndSettle();

    store.failWriteKeys.add('ridewise_account_credentials_v1');

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_new_password_field')),
        matching: find.byType(TextField),
      ),
      'NewValidPass1!',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('forgot_confirm_password_field')),
        matching: find.byType(TextField),
      ),
      'NewValidPass1!',
    );
    await tester.tap(find.byKey(const Key('forgot_reset_password_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('forgot_success_view')), findsNothing);
    expect(find.byKey(const Key('forgot_error_banner')), findsOneWidget);
  });

  testWidgets(
      'AccountCredentialsScreen highlights only clickable legal links, opens sheets, aligns checkbox, and wraps cleanly',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final registrationService = LocalRegistrationService(
      localAccountService: LocalAccountService(store: store),
    );
    final registrationData = RegistrationData()
      ..setRole(AccountRole.cyclist);

    tester.view.physicalSize = const Size(900, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: AccountCredentialsScreen(
          registrationData: registrationData,
          registrationService: registrationService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final termsRichText = find.byWidgetPredicate(
      (w) =>
          w is RichText &&
          w.text.toPlainText() ==
              'I agree to the Terms and Conditions and have read the Privacy Policy.',
    );
    expect(termsRichText, findsOneWidget);

    final richTextWidget = tester.widget<RichText>(termsRichText);
    final rootSpan = richTextWidget.text as TextSpan;
    final spans = rootSpan.children!.cast<TextSpan>();

    // Only Terms and Conditions and Privacy Policy have recognizers and underline
    expect(spans[0].text, 'I agree to the ');
    expect(spans[0].recognizer, isNull);
    expect(spans[1].text, 'Terms and Conditions');
    expect(spans[1].recognizer, isNotNull);
    expect(spans[1].style?.decoration, TextDecoration.underline);
    expect(spans[2].text, ' and have read the ');
    expect(spans[2].recognizer, isNull);
    expect(spans[3].text, 'Privacy Policy');
    expect(spans[3].recognizer, isNotNull);
    expect(spans[3].style?.decoration, TextDecoration.underline);
    expect(spans[4].text, '.');
    expect(spans[4].recognizer, isNull);

    // Wide screen stays on 1 line; checkbox aligns with first line
    final checkboxRect =
        tester.getRect(find.byKey(const Key('credentials_terms_checkbox')));
    final textRect = tester.getRect(termsRichText);
    expect(textRect.height, lessThanOrEqualTo(24));
    expect((checkboxRect.top - textRect.top).abs(), lessThanOrEqualTo(2.0));

    // Clicking Terms and Conditions opens Terms sheet
    (spans[1].recognizer as dynamic).onTap();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('legal_document_sheet')), findsOneWidget);
    expect(find.text('LEGAL · TERMS'), findsOneWidget);
    await tester.tap(find.byKey(const Key('legal_document_done_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('legal_document_sheet')), findsNothing);

    // Clicking Privacy Policy opens Privacy sheet
    (spans[3].recognizer as dynamic).onTap();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('legal_document_sheet')), findsOneWidget);
    expect(find.text('LEGAL · PRIVACY'), findsOneWidget);
    await tester.tap(find.byKey(const Key('legal_document_close_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('legal_document_sheet')), findsNothing);
  });

  testWidgets(
      'PersonalInfoScreen warns on duplicate username, email, and mobile number before advancing',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final accountService = LocalAccountService(
      store: store,
      passwordHasher: Pbkdf2PasswordHasher(iterations: 10000),
    );
    await accountService.registerAccount(
      _buildValidRegistrationData(
        username: 'existinguser',
        email: 'existing@ridewise.app',
        mobileNumber: '09171234567',
      ),
    );
    await accountService.clearSession();

    final registrationData = RegistrationData()..setRole(AccountRole.cyclist);
    var continued = false;

    await tester.pumpWidget(
      MaterialApp(
        home: PersonalInfoScreen(
          registrationData: registrationData,
          localAccountService: accountService,
          onContinue: () => continued = true,
        ),
      ),
    );

    final textFields = find.byType(TextField);
    await tester.enterText(textFields.at(0), 'Jamie');
    await tester.enterText(textFields.at(1), 'Cruz');
    await tester.enterText(textFields.at(2), 'ExistingUser');
    await tester.enterText(textFields.at(3), 'EXISTING@ridewise.app');
    await tester.enterText(textFields.at(4), '09171234567');
    await tester.tap(textFields.at(5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select Gender'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Woman').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(continued, isFalse);
    expect(
      find.text(
        'That username is already registered on this device. Please choose another.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'An account with this email address already exists on this device.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'An account with this mobile number already exists on this device.',
      ),
      findsOneWidget,
    );

    // Change all three to unique values -> advances cleanly
    await tester.enterText(textFields.at(2), 'freshuser');
    await tester.enterText(textFields.at(3), 'fresh@ridewise.app');
    await tester.enterText(textFields.at(4), '09189998877');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(continued, isTrue);
  });

  testWidgets('AccountCredentialsScreen enforces 12-character password minimum',
      (WidgetTester tester) async {
    final store = InMemoryLocalAccountStore();
    final registrationService = LocalRegistrationService(
      localAccountService: LocalAccountService(store: store),
    );
    final registrationData = RegistrationData()
      ..setRole(AccountRole.cyclist);

    await tester.pumpWidget(
      MaterialApp(
        home: AccountCredentialsScreen(
          registrationData: registrationData,
          registrationService: registrationService,
        ),
      ),
    );

    expect(find.text('At least 12 characters'), findsOneWidget);
    expect(find.text('At least 8 characters'), findsNothing);

    final fields = find.byType(TextField);
    // 11 characters -> rejected
    await tester.enterText(fields.at(0), 'ShortPass1!');
    await tester.enterText(fields.at(1), 'ShortPass1!');
    await tester.tap(find.byKey(const Key('credentials_terms_checkbox')));
    await tester.pumpAndSettle();
    expect(AuthValidation.hasMinLength('ShortPass1!'), isFalse);

    // 12 characters -> accepted
    await tester.enterText(fields.at(0), 'LongerPass1!');
    await tester.enterText(fields.at(1), 'LongerPass1!');
    await tester.pumpAndSettle();
    expect(AuthValidation.hasMinLength('LongerPass1!'), isTrue);
    expect(find.text('Good password'), findsOneWidget);
  });
}

class _FailingWriteStore extends InMemoryLocalAccountStore {
  final Set<String> failWriteKeys = {};

  @override
  Future<bool> writeString(String key, String value) async {
    if (failWriteKeys.contains(key)) {
      return false;
    }
    return super.writeString(key, value);
  }
}

class _FakeFaceVerificationService implements FaceVerificationService {
  final List<String> clearedPaths = [];

  @override
  Future<void> clearTemporaryFiles(List<File?> files) async {
    for (final file in files) {
      if (file != null) {
        clearedPaths.add(file.path);
      }
    }
  }

  @override
  Future<void> dispose() async {}

  @override
  Future<IdFaceCaptureResult> extractIdFace(File capturedIdImage) async {
    return IdFaceCaptureResult.failure('Not used in launcher test');
  }

  @override
  Future<FaceVerificationResult> verifyLiveFace({
    required IdFaceCaptureResult idFace,
    required File liveSelfieImage,
  }) async {
    return FaceVerificationResult.error('Not used in launcher test');
  }
}

class _FakeProfessionalDocumentPicker implements ProfessionalDocumentPicker {
  final List<DocumentPickResult> certResults;
  final List<DocumentPickResult> supportingResults;
  int _certCall = 0;
  int _supportingCall = 0;

  _FakeProfessionalDocumentPicker({
    required this.certResults,
    required this.supportingResults,
  });

  @override
  Future<DocumentPickResult> pickCertifications() async {
    if (_certCall >= certResults.length) {
      return const DocumentPickResult(cancelled: true);
    }
    return certResults[_certCall++];
  }

  @override
  Future<DocumentPickResult> pickSupportingDocuments() async {
    if (_supportingCall >= supportingResults.length) {
      return const DocumentPickResult(cancelled: true);
    }
    return supportingResults[_supportingCall++];
  }
}
