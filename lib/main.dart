import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/supabase_config.dart';
import 'models/local_account.dart';
import 'models/registration_data.dart';
import 'screens/account_credentials_screen.dart';
import 'screens/auth/email_link_verified_screen.dart';
import 'screens/auth/email_verification_screen.dart';
import 'screens/auth/sign_in_screen.dart';
import 'screens/choose_account_screen.dart';
import 'screens/home/landing_screen.dart';
import 'screens/onboarding/face_verification_screen.dart';
import 'screens/onboarding/next_onboarding_screen.dart';
import 'screens/onboarding/professional_details_screen.dart';
import 'screens/onboarding/professional_registration_screen.dart';
import 'screens/onboarding/professional_submission_success_screen.dart';
import 'screens/onboarding/registration_success_screen.dart';
import 'screens/personal_info_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/account_repository.dart';
import 'services/auth_service.dart';
import 'services/face_verification_service.dart';
import 'services/local_account_service.dart';
import 'services/professional_document_picker_service.dart';
import 'services/registration_service.dart';
import 'services/supabase/supabase_account_repository.dart';
import 'services/supabase/supabase_auth_service.dart';
import 'services/supabase/supabase_chat_service.dart';
import 'services/supabase/supabase_error_mapper.dart';
import 'services/supabase/supabase_registration_service.dart';
import 'theme/app_colors.dart';
import 'services/chat_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final initialUri = kIsWeb ? Uri.base : null;
  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      anonKey: SupabaseConfig.publishableKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
  }
  runApp(RideWiseApp(initialUri: initialUri));
}

class RideWiseApp extends StatefulWidget {
  final LocalAccountService? localAccountService;
  final AccountRepository? accountRepository;
  final RegistrationAvailabilityChecker? availabilityChecker;
  final RegistrationService? registrationService;
  final AuthService? authService;
  final ProfessionalDocumentPicker? documentPicker;
  final FaceVerificationService? faceVerificationService;
  final Uri? initialUri;
  final bool? initialEmailVerified;

  const RideWiseApp({
    super.key,
    this.localAccountService,
    this.accountRepository,
    this.availabilityChecker,
    this.registrationService,
    this.authService,
    this.documentPicker,
    this.faceVerificationService,
    this.initialUri,
    this.initialEmailVerified,
  });

  @override
  State<RideWiseApp> createState() => _RideWiseAppState();
}

class _RideWiseAppState extends State<RideWiseApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  late final LocalAccountService? _localAccountService;
  late final AccountRepository _accountRepository;
  late final RegistrationAvailabilityChecker _availabilityChecker;
  late final RegistrationService _registrationService;
  late final AuthService _authService;
  late final bool _ownsAuthService;
  late final ProfessionalDocumentPicker _documentPicker;

  LocalAccount? _authenticatedAccount;
  bool _showSignInRoot = false;
  bool _showEmailVerifiedScreen = false;
  String? _verifiedEmail;
  String? _initialAuthErrorMessage;
  StreamSubscription<AuthState>? _supabaseAuthSubscription;

  @override
  void initState() {
    super.initState();
    final useSupabase = widget.localAccountService == null &&
        widget.registrationService == null &&
        widget.authService == null &&
        widget.accountRepository == null &&
        SupabaseConfig.isConfigured;

    if (useSupabase) {
      final client = Supabase.instance.client;
      final supabaseRepo = SupabaseAccountRepository(client: client);
      _localAccountService = null;
      _accountRepository = supabaseRepo;
      _availabilityChecker = supabaseRepo;
      _registrationService = SupabaseRegistrationService(
        client: client,
        accountRepository: supabaseRepo,
      );
      _ownsAuthService = true;
      _authService = SupabaseAuthService(
        client: client,
        accountRepository: supabaseRepo,
      );
      
      // Inject Supabase ChatService
      ChatService.setCurrentService(SupabaseChatService(
        client: client,
        accountRepository: supabaseRepo,
      ));
    } else {
      final local = widget.localAccountService ?? LocalAccountService();
      _localAccountService = local;
      _accountRepository = widget.accountRepository ?? local;
      _availabilityChecker = widget.availabilityChecker ?? local;
      _registrationService = widget.registrationService ??
          LocalRegistrationService(localAccountService: local);
      _ownsAuthService = widget.authService == null;
      _authService = widget.authService ??
          LocalAuthService(localAccountService: local);

      // Inject Local ChatService with repository
      final chatService = ChatService();
      chatService.setAccountRepository(_accountRepository);
    }

    _documentPicker =
        widget.documentPicker ?? const DeviceProfessionalDocumentPicker();

    final effectiveUri = widget.initialUri ?? (kIsWeb ? Uri.base : null);
    if (effectiveUri != null && (useSupabase || widget.initialUri != null)) {
      _initialAuthErrorMessage =
          SupabaseErrorMapper.extractAuthCallbackErrorMessage(effectiveUri);
    }

    final isVerificationCallback = widget.initialEmailVerified ??
        (effectiveUri != null &&
            SupabaseErrorMapper.isEmailVerificationCallback(effectiveUri));
    if (isVerificationCallback && _initialAuthErrorMessage == null) {
      _showEmailVerifiedScreen = true;
    }

    if (useSupabase) {
      _supabaseAuthSubscription =
          Supabase.instance.client.auth.onAuthStateChange.listen((authState) {
        if (!mounted) return;
        if (authState.event == AuthChangeEvent.passwordRecovery &&
            _showEmailVerifiedScreen) {
          setState(() {
            _showEmailVerifiedScreen = false;
          });
          return;
        }
        final email = authState.session?.user.email;
        if (_showEmailVerifiedScreen) {
          if (email != null && email.isNotEmpty) {
            setState(() {
              _verifiedEmail = email;
            });
          }
          if (authState.event == AuthChangeEvent.signedIn &&
              _authenticatedAccount == null) {
            _restoreSession();
          }
        }
      });
    }

    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final restoredAccount = await _authService.restoreAuthenticatedAccount();
    if (restoredAccount != null) {
      ChatService().setCurrentUser(restoredAccount);
    }
    final hasAccounts = await _authService.hasRegisteredAccounts();
    if (!mounted) return;
    setState(() {
      _authenticatedAccount = restoredAccount;
      if (_showEmailVerifiedScreen && restoredAccount != null) {
        _verifiedEmail ??= restoredAccount.email;
      }
      _showSignInRoot = restoredAccount == null &&
          (hasAccounts || _initialAuthErrorMessage != null);
    });
  }

  @override
  void dispose() {
    _supabaseAuthSubscription?.cancel();
    if (_ownsAuthService) {
      _authService.dispose();
    }
    super.dispose();
  }

  Route<void> _buildSlideRoute(Widget screen) {
    return PageRouteBuilder<void>(
      pageBuilder: (context, animation, secondaryAnimation) => screen,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final offsetAnimation = Tween<Offset>(
          begin: const Offset(0.12, 0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        );
        final fadeAnimation = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOut,
        );
        return FadeTransition(
          opacity: fadeAnimation,
          child: SlideTransition(
            position: offsetAnimation,
            child: child,
          ),
        );
      },
    );
  }

  void _handleAuthenticated(LocalAccount account) {
    ChatService().setCurrentUser(account);
    setState(() {
      _authenticatedAccount = account;
      _showSignInRoot = false;
    });
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  Future<void> _handleLogout() async {
    await _authService.signOut();
    ChatService().clearData();
    if (!mounted) return;
    setState(() {
      _authenticatedAccount = null;
      _showSignInRoot = true;
    });
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  void _openChooseAccount(BuildContext navContext) {
    Navigator.of(navContext).push(
      _buildSlideRoute(
        _RegistrationFlowHost(
          registrationService: _registrationService,
          localAccountService: _localAccountService,
          accountRepository: _accountRepository,
          availabilityChecker: _availabilityChecker,
          documentPicker: _documentPicker,
          faceVerificationService: widget.faceVerificationService,
          onAccountUpdated: (account) {
            if (!mounted || _authenticatedAccount == null) return;
            setState(() {
              _authenticatedAccount = account;
            });
          },
          onCompleteToLanding: _handleAuthenticated,
          buildRoute: _buildSlideRoute,
        ),
      ),
    );
  }

  void _openSignIn(BuildContext navContext) {
    Navigator.of(navContext).push(
      _buildSlideRoute(
        Builder(
          builder: (signInContext) => SignInScreen(
            authService: _authService,
            onClose: () => Navigator.of(signInContext).pop(),
            onAuthenticated: _handleAuthenticated,
            onCreateAccount: () => _openChooseAccount(signInContext),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AccountRepository>.value(value: _accountRepository),
        Provider<AuthService>.value(value: _authService),
        Provider<RegistrationService>.value(value: _registrationService),
      ],
      child: MaterialApp(
        title: 'RideWise',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navigatorKey,
        theme: ThemeData(
          scaffoldBackgroundColor: AppColors.screenBg,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.brandDarkGreen,
            primary: AppColors.brandDarkGreen,
            surface: AppColors.screenBg,
          ),
          useMaterial3: true,
        ),
        onGenerateRoute: (settings) {
          if (settings.name == '/email-verified') {
            return _buildSlideRoute(
              EmailLinkVerifiedScreen(
                email: _verifiedEmail ?? _authenticatedAccount?.email,
                buttonLabel: _authenticatedAccount != null
                    ? 'Continue in RideWise'
                    : 'Go to Sign In',
                onContinue: () {
                  setState(() {
                    _showEmailVerifiedScreen = false;
                    if (_authenticatedAccount == null) {
                      _showSignInRoot = true;
                    }
                  });
                  _navigatorKey.currentState?.popUntil((route) => route.isFirst);
                },
              ),
            );
          }
          return null;
        },
        home: Builder(
          builder: (navContext) {
            final activeAccount = _authenticatedAccount;
            if (_showEmailVerifiedScreen) {
              return EmailLinkVerifiedScreen(
                email: _verifiedEmail ?? activeAccount?.email,
                buttonLabel: activeAccount != null
                    ? 'Continue in RideWise'
                    : 'Go to Sign In',
                onContinue: () {
                  setState(() {
                    _showEmailVerifiedScreen = false;
                    if (activeAccount == null) {
                      _showSignInRoot = true;
                    }
                  });
                },
              );
            }
            if (activeAccount != null) {
              return LandingScreen(
                key: ValueKey('landing_${activeAccount.id}'),
                account: activeAccount,
                onLogout: _handleLogout,
                accountRepository: _accountRepository,
              );
            }
            if (_showSignInRoot) {
              return SignInScreen(
                authService: _authService,
                initialErrorMessage: _initialAuthErrorMessage,
                onClose: () {
                  setState(() {
                    _showSignInRoot = false;
                    _initialAuthErrorMessage = null;
                  });
                },
                onAuthenticated: _handleAuthenticated,
                onCreateAccount: () => _openChooseAccount(navContext),
              );
            }
            return WelcomeScreen(
              onGetStarted: () => _openChooseAccount(navContext),
              onSignIn: () => _openSignIn(navContext),
            );
          },
        ),
      ),
    );
  }
}

class _RegistrationFlowHost extends StatefulWidget {
  final RegistrationService registrationService;
  final LocalAccountService? localAccountService;
  final AccountRepository accountRepository;
  final RegistrationAvailabilityChecker availabilityChecker;
  final ProfessionalDocumentPicker documentPicker;
  final FaceVerificationService? faceVerificationService;
  final ValueChanged<LocalAccount> onAccountUpdated;
  final ValueChanged<LocalAccount> onCompleteToLanding;
  final Route<void> Function(Widget) buildRoute;

  const _RegistrationFlowHost({
    required this.registrationService,
    required this.localAccountService,
    required this.accountRepository,
    required this.availabilityChecker,
    required this.documentPicker,
    required this.faceVerificationService,
    required this.onAccountUpdated,
    required this.onCompleteToLanding,
    required this.buildRoute,
  });

  @override
  State<_RegistrationFlowHost> createState() => _RegistrationFlowHostState();
}

class _RegistrationFlowHostState extends State<_RegistrationFlowHost> {
  final RegistrationData _registrationData = RegistrationData();

  @override
  void dispose() {
    _registrationData.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _ChooseAccountRoute(
      registrationData: _registrationData,
      registrationService: widget.registrationService,
      localAccountService: widget.localAccountService,
      accountRepository: widget.accountRepository,
      availabilityChecker: widget.availabilityChecker,
      documentPicker: widget.documentPicker,
      faceVerificationService: widget.faceVerificationService,
      onAccountCreated: widget.onAccountUpdated,
      onCompleteToLanding: widget.onCompleteToLanding,
      buildRoute: widget.buildRoute,
    );
  }
}

class _ChooseAccountRoute extends StatelessWidget {
  final RegistrationData registrationData;
  final RegistrationService registrationService;
  final LocalAccountService? localAccountService;
  final AccountRepository accountRepository;
  final RegistrationAvailabilityChecker availabilityChecker;
  final ProfessionalDocumentPicker documentPicker;
  final FaceVerificationService? faceVerificationService;
  final ValueChanged<LocalAccount> onAccountCreated;
  final ValueChanged<LocalAccount> onCompleteToLanding;
  final Route<void> Function(Widget) buildRoute;

  const _ChooseAccountRoute({
    required this.registrationData,
    required this.registrationService,
    required this.localAccountService,
    required this.accountRepository,
    required this.availabilityChecker,
    required this.documentPicker,
    required this.faceVerificationService,
    required this.onAccountCreated,
    required this.onCompleteToLanding,
    required this.buildRoute,
  });

  @override
  Widget build(BuildContext context) {
    return ChooseAccountScreen(
      registrationData: registrationData,
      onBack: () => Navigator.of(context).pop(),
      onContinue: () {
        if (!registrationData.hasAnyRole) return;
        Navigator.of(context).push(
          buildRoute(
            _PersonalInfoRoute(
              registrationData: registrationData,
              registrationService: registrationService,
              localAccountService: localAccountService,
              accountRepository: accountRepository,
              availabilityChecker: availabilityChecker,
              documentPicker: documentPicker,
              faceVerificationService: faceVerificationService,
              onAccountCreated: onAccountCreated,
              onCompleteToLanding: onCompleteToLanding,
              buildRoute: buildRoute,
            ),
          ),
        );
      },
    );
  }
}

class _PersonalInfoRoute extends StatelessWidget {
  final RegistrationData registrationData;
  final RegistrationService registrationService;
  final LocalAccountService? localAccountService;
  final AccountRepository accountRepository;
  final RegistrationAvailabilityChecker availabilityChecker;
  final ProfessionalDocumentPicker documentPicker;
  final FaceVerificationService? faceVerificationService;
  final ValueChanged<LocalAccount> onAccountCreated;
  final ValueChanged<LocalAccount> onCompleteToLanding;
  final Route<void> Function(Widget) buildRoute;

  const _PersonalInfoRoute({
    required this.registrationData,
    required this.registrationService,
    required this.localAccountService,
    required this.accountRepository,
    required this.availabilityChecker,
    required this.documentPicker,
    required this.faceVerificationService,
    required this.onAccountCreated,
    required this.onCompleteToLanding,
    required this.buildRoute,
  });

  @override
  Widget build(BuildContext context) {
    return PersonalInfoScreen(
      registrationData: registrationData,
      localAccountService: localAccountService,
      availabilityChecker: availabilityChecker,
      onBack: () => Navigator.of(context).pop(),
      onContinue: () {
        Navigator.of(context).push(
          buildRoute(
            _AccountCredentialsRoute(
              registrationData: registrationData,
              registrationService: registrationService,
              localAccountService: localAccountService,
              accountRepository: accountRepository,
              documentPicker: documentPicker,
              faceVerificationService: faceVerificationService,
              onAccountCreated: onAccountCreated,
              onCompleteToLanding: onCompleteToLanding,
              buildRoute: buildRoute,
            ),
          ),
        );
      },
    );
  }
}

class _AccountCredentialsRoute extends StatelessWidget {
  final RegistrationData registrationData;
  final RegistrationService registrationService;
  final LocalAccountService? localAccountService;
  final AccountRepository accountRepository;
  final ProfessionalDocumentPicker documentPicker;
  final FaceVerificationService? faceVerificationService;
  final ValueChanged<LocalAccount> onAccountCreated;
  final ValueChanged<LocalAccount> onCompleteToLanding;
  final Route<void> Function(Widget) buildRoute;

  const _AccountCredentialsRoute({
    required this.registrationData,
    required this.registrationService,
    required this.localAccountService,
    required this.accountRepository,
    required this.documentPicker,
    required this.faceVerificationService,
    required this.onAccountCreated,
    required this.onCompleteToLanding,
    required this.buildRoute,
  });

  void _pushRegistrationSuccess(
    BuildContext context,
    LocalAccount savedAccount,
  ) {
    onAccountCreated(savedAccount);
    Navigator.of(context).push(
      buildRoute(
        _RegistrationSuccessRoute(
          account: savedAccount,
          registrationData: registrationData,
          localAccountService: localAccountService,
          accountRepository: accountRepository,
          documentPicker: documentPicker,
          faceVerificationService: faceVerificationService,
          onAccountUpdated: onAccountCreated,
          onCompleteToLanding: onCompleteToLanding,
          buildRoute: buildRoute,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AccountCredentialsScreen(
      registrationData: registrationData,
      registrationService: registrationService,
      onBack: () => Navigator.of(context).pop(),
      onEmailVerificationRequired: (submission) {
        final email = submission.pendingEmail ?? registrationData.email.trim();
        Navigator.of(context).push(
          buildRoute(
            Builder(
              builder: (verifyContext) => EmailVerificationScreen(
                email: email,
                currentStep: 3,
                onSessionStream: registrationService.watchEmailConfirmation(
                  email: email,
                ),
                onCheckConfirmation: () =>
                    registrationService.completeEmailConfirmation(
                  email: email,
                  password: registrationData.password,
                ),
                onResendLink: () =>
                    registrationService.resendSignUpConfirmation(
                  email: email,
                ),
                onVerified: (verifiedAccount) {
                  _pushRegistrationSuccess(verifyContext, verifiedAccount);
                },
              ),
            ),
          ),
        );
      },
      onRegistrationSuccess: (savedAccount) {
        _pushRegistrationSuccess(context, savedAccount);
      },
    );
  }
}

class _RegistrationSuccessRoute extends StatelessWidget {
  final LocalAccount account;
  final RegistrationData registrationData;
  final LocalAccountService? localAccountService;
  final AccountRepository accountRepository;
  final ProfessionalDocumentPicker documentPicker;
  final FaceVerificationService? faceVerificationService;
  final ValueChanged<LocalAccount> onAccountUpdated;
  final ValueChanged<LocalAccount> onCompleteToLanding;
  final Route<void> Function(Widget) buildRoute;

  const _RegistrationSuccessRoute({
    required this.account,
    required this.registrationData,
    required this.localAccountService,
    required this.accountRepository,
    required this.documentPicker,
    required this.faceVerificationService,
    required this.onAccountUpdated,
    required this.onCompleteToLanding,
    required this.buildRoute,
  });

  @override
  Widget build(BuildContext context) {
    return RegistrationSuccessScreen(
      account: account,
      onBack: () => Navigator.of(context).pop(),
      onContinue: () {
        Navigator.of(context).push(
          buildRoute(
            _FaceVerificationRoute(
              account: account,
              registrationData: registrationData,
              localAccountService: localAccountService,
              accountRepository: accountRepository,
              documentPicker: documentPicker,
              faceVerificationService: faceVerificationService,
              onAccountUpdated: onAccountUpdated,
              onCompleteToLanding: onCompleteToLanding,
              buildRoute: buildRoute,
            ),
          ),
        );
      },
    );
  }
}

class _FaceVerificationRoute extends StatelessWidget {
  final LocalAccount account;
  final RegistrationData registrationData;
  final LocalAccountService? localAccountService;
  final AccountRepository accountRepository;
  final ProfessionalDocumentPicker documentPicker;
  final FaceVerificationService? faceVerificationService;
  final ValueChanged<LocalAccount> onAccountUpdated;
  final ValueChanged<LocalAccount> onCompleteToLanding;
  final Route<void> Function(Widget) buildRoute;

  const _FaceVerificationRoute({
    required this.account,
    required this.registrationData,
    required this.localAccountService,
    required this.accountRepository,
    required this.documentPicker,
    required this.faceVerificationService,
    required this.onAccountUpdated,
    required this.onCompleteToLanding,
    required this.buildRoute,
  });

  void _advanceAfterFaceVerification(BuildContext context) {
    if (account.hasRole(AccountRole.fitter)) {
      Navigator.of(context).push(
        buildRoute(
          _ProfessionalRegistrationRoute(
            account: account,
            registrationData: registrationData,
            localAccountService: localAccountService,
            accountRepository: accountRepository,
            documentPicker: documentPicker,
            onAccountUpdated: onAccountUpdated,
            onCompleteToLanding: onCompleteToLanding,
            buildRoute: buildRoute,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      buildRoute(
        Builder(
          builder: (nextContext) => NextOnboardingScreen(
            account: account,
            onBack: () => Navigator.of(nextContext).pop(),
            onContinue: () => onCompleteToLanding(account),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FaceVerificationScreen(
      account: account,
      faceVerificationService: faceVerificationService,
      accountRepository: accountRepository,
      onBack: () => Navigator.of(context).pop(),
      onSkip: () => _advanceAfterFaceVerification(context),
      onVerified: () => _advanceAfterFaceVerification(context),
    );
  }
}

class _ProfessionalRegistrationRoute extends StatelessWidget {
  final LocalAccount account;
  final RegistrationData registrationData;
  final LocalAccountService? localAccountService;
  final AccountRepository accountRepository;
  final ProfessionalDocumentPicker documentPicker;
  final ValueChanged<LocalAccount> onAccountUpdated;
  final ValueChanged<LocalAccount> onCompleteToLanding;
  final Route<void> Function(Widget) buildRoute;

  const _ProfessionalRegistrationRoute({
    required this.account,
    required this.registrationData,
    required this.localAccountService,
    required this.accountRepository,
    required this.documentPicker,
    required this.onAccountUpdated,
    required this.onCompleteToLanding,
    required this.buildRoute,
  });

  @override
  Widget build(BuildContext context) {
    return ProfessionalRegistrationScreen(
      registrationData: registrationData,
      onBack: () => Navigator.of(context).pop(),
      onSkip: () {
        Navigator.of(context).push(
          buildRoute(
            Builder(
              builder: (nextContext) => NextOnboardingScreen(
                account: account,
                onBack: () => Navigator.of(nextContext).pop(),
                onContinue: () => onCompleteToLanding(account),
              ),
            ),
          ),
        );
      },
      onContinue: () {
        Navigator.of(context).push(
          buildRoute(
            _ProfessionalDetailsRoute(
              account: account,
              registrationData: registrationData,
              localAccountService: localAccountService,
              accountRepository: accountRepository,
              documentPicker: documentPicker,
              onAccountUpdated: onAccountUpdated,
              onCompleteToLanding: onCompleteToLanding,
              buildRoute: buildRoute,
            ),
          ),
        );
      },
    );
  }
}

class _ProfessionalDetailsRoute extends StatelessWidget {
  final LocalAccount account;
  final RegistrationData registrationData;
  final LocalAccountService? localAccountService;
  final AccountRepository accountRepository;
  final ProfessionalDocumentPicker documentPicker;
  final ValueChanged<LocalAccount> onAccountUpdated;
  final ValueChanged<LocalAccount> onCompleteToLanding;
  final Route<void> Function(Widget) buildRoute;

  const _ProfessionalDetailsRoute({
    required this.account,
    required this.registrationData,
    required this.localAccountService,
    required this.accountRepository,
    required this.documentPicker,
    required this.onAccountUpdated,
    required this.onCompleteToLanding,
    required this.buildRoute,
  });

  @override
  Widget build(BuildContext context) {
    return ProfessionalDetailsScreen(
      account: account,
      registrationData: registrationData,
      localAccountService: localAccountService,
      accountRepository: accountRepository,
      documentPicker: documentPicker,
      onBack: () => Navigator.of(context).pop(),
      onSubmitSuccess: (updatedAccount) {
        onAccountUpdated(updatedAccount);
        Navigator.of(context).push(
          buildRoute(
            _ProfessionalSubmissionSuccessRoute(
              account: updatedAccount,
              onCompleteToLanding: onCompleteToLanding,
              buildRoute: buildRoute,
            ),
          ),
        );
      },
    );
  }
}

class _ProfessionalSubmissionSuccessRoute extends StatelessWidget {
  final LocalAccount account;
  final ValueChanged<LocalAccount> onCompleteToLanding;
  final Route<void> Function(Widget) buildRoute;

  const _ProfessionalSubmissionSuccessRoute({
    required this.account,
    required this.onCompleteToLanding,
    required this.buildRoute,
  });

  @override
  Widget build(BuildContext context) {
    return ProfessionalSubmissionSuccessScreen(
      account: account,
      onBack: () => Navigator.of(context).pop(),
      onExploreApp: () {
        Navigator.of(context).push(
          buildRoute(
            Builder(
              builder: (nextContext) => NextOnboardingScreen(
                account: account,
                onBack: () => Navigator.of(nextContext).pop(),
                onContinue: () => onCompleteToLanding(account),
              ),
            ),
          ),
        );
      },
    );
  }
}
