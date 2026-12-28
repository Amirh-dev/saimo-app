import 'dart:async';

import 'package:ferry/ferry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/app/app.dart';
import 'package:simo_learn/utils/app_theme.dart';
import 'package:simo_learn/utils/colors.dart';
import '../tasks/support/app_fonts.dart';
import 'package:simo_learn/features/goals/cubit/goals_cubit.dart';
import 'package:simo_learn/features/goals/goals_repository.dart';
import 'package:simo_learn/presentation/screens/goals/index.dart' show GoalScreen;
// gql_exec is exposed by Ferry for the in-memory test link.
// ignore: depend_on_referenced_packages
import 'package:gql_exec/gql_exec.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/dashboard/cubit/dashboard_cubit.dart';
import 'package:simo_learn/features/dashboard/dashboard_repository.dart';
import 'package:simo_learn/features/focus/focus_mode.dart';
import 'package:simo_learn/features/profile/profile_cubit.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/profile/index.dart';
import 'package:simo_learn/presentation/screens/profile/friendship_models.dart';
import 'package:simo_learn/presentation/widgets/app_bottom_navigation_bar.dart';
// url_launcher's platform interface, so launches can be recorded.
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/link.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _FocusPhone implements FocusPlatform {
  @override
  Future<Set<FocusNeed>?> missing() async => {};
  @override
  Future<void> open(FocusNeed need) async {}
  @override
  Future<List<PhoneApp>> apps() async => const [];
  @override
  Future<void> start({required bool quiet, required Set<String> apps, required DateTime until}) async {}
  @override
  Future<void> stop() async {}
}

void main() {
  testWidgets('profile uses shape-matched shimmer until server data arrives',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repository = _DelayedProfileGraphQLRepository(storage);

    await tester.pumpWidget(
      _profileTestApp(repository, const ProfileScreen()),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey('profile-loading-shimmer')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('profile-summary-shimmer')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('profile-account-menu-shimmer')),
      findsOneWidget,
    );
    expect(find.text('علیرضا یوسفی'), findsNothing);
    expect(find.text('علی رضایی'), findsNothing);

    repository.completeProfile();
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('profile-loading-shimmer')),
      findsNothing,
    );
    expect(find.text('علی رضایی'), findsOneWidget);
  });

  testWidgets('account details opens the reference edit sheet', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repository = _ProfileGraphQLRepository(storage);

    await tester.pumpWidget(
      _profileTestApp(repository, const ProfileScreen()),
    );
    await tester.pumpAndSettle();

    final accountDetails = find.byKey(
      const ValueKey('open-account-details'),
    );
    await tester.ensureVisible(accountDetails);
    await tester.pumpAndSettle();
    await tester.tap(accountDetails);
    await tester.pumpAndSettle();

    expect(find.text('مشخصات حساب'), findsOneWidget);
    expect(find.text('علی رضایی'), findsWidgets);
    expect(find.text('۰۹۳۸۰۶۱۹۱۹۵'), findsOneWidget);
    expect(find.text('ریاضی'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('open-profile-edit-sheet')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('profile-edit-sheet')),
      findsOneWidget,
    );
    expect(find.text('ویرایش مشخصات'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('profile-phone-number-field')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('profile-major-field')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('profile-birth-date-field')),
      findsOneWidget,
    );

    final firstNameField = tester.widget<TextFormField>(
      find.descendant(
        of: find.byKey(const ValueKey('profile-first-name-field')),
        matching: find.byType(TextFormField),
      ),
    );
    final lastNameField = tester.widget<TextFormField>(
      find.descendant(
        of: find.byKey(const ValueKey('profile-last-name-field')),
        matching: find.byType(TextFormField),
      ),
    );
    expect(firstNameField.controller?.text, 'علی');
    expect(lastNameField.controller?.text, 'رضایی');
  });

  testWidgets('settings item opens the reference settings panel',
      (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'سایمو',
      packageName: 'simo.learn',
      version: '1.0.1',
      buildNumber: '1',
      buildSignature: '',
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repository = _ProfileGraphQLRepository(storage);

    await tester.pumpWidget(
      _profileTestApp(repository, const ProfileScreen()),
    );
    await tester.pumpAndSettle();

    final settings = find.byKey(const ValueKey('open-profile-settings'));
    await tester.ensureVisible(settings);
    await tester.pumpAndSettle();
    await tester.tap(settings);
    await tester.pumpAndSettle();

    expect(find.text('اخبار و اطلاع‌رسانی‌ها'), findsOneWidget);
    expect(find.text('نسخه ۱.۰.۱'), findsOneWidget);
    expect(find.text('ذخیره'), findsNothing);

    // The switch saves the moment it flips.
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('settings-news')),
        matching: find.byType(GestureDetector),
      ).last,
    );
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('profile_news_enabled'), isTrue);

    // The credit under the version opens the studio's website.
    final launcher = _FakeUrlLauncher();
    UrlLauncherPlatform.instance = launcher;
    final credit = find.byKey(const ValueKey('made-by-ravi'));
    expect(find.text('تیم راوی'), findsOneWidget);
    await tester.ensureVisible(credit);
    await tester.pumpAndSettle();
    await tester.tap(credit);
    await tester.pumpAndSettle();
    expect(launcher.launched, ['https://ravisite.com']);
  });

  testWidgets('settings hold the app lock and the silence of study time', (tester) async {
    PackageInfo.setMockInitialValues(appName: 'سایمو', packageName: 'simo.learn', version: '1.0.1', buildNumber: '1', buildSignature: '');
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(loadAppFonts);
    SharedPreferences.setMockInitialValues({'focus_locked_apps': <String>['a', 'b', 'c']});
    final before = FocusMode.instance;
    final focus = FocusMode.instance = FocusMode(TaskTimerService.instance, _FocusPhone());
    await focus.attach();
    addTearDown(() {
      focus.detach();
      FocusMode.instance = before;
    });
    final storage = await TokenStorage.create();
    await tester.pumpWidget(RepaintBoundary(
      key: const ValueKey('settings-shot'),
      child: _profileTestApp(_ProfileGraphQLRepository(storage), const ProfileScreen()),
    ));
    await tester.pumpAndSettle();
    final settings = find.byKey(const ValueKey('open-profile-settings'));
    await tester.ensureVisible(settings);
    await tester.pumpAndSettle();
    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(find.text('تا درست تموم نشده، سراغشون نرو'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-lock')));
    await tester.pumpAndSettle();
    expect(focus.lockReady, isTrue);
    expect(find.text('موقع درس، ۳ تا برنامه قفله'), findsOneWidget);
    // Day, night and smart sit at the top of the settings.
    addTearDown(AppTheme.instance.debugReset);
    for (final label in ['روز', 'شب', 'هوشمند']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('theme-smart')));
    await tester.pump();
    expect(AppTheme.instance.choice, AppThemeChoice.smart);
    await tester.tap(find.byKey(const ValueKey('theme-dark')));
    await tester.pump();
    expect(ThemeColor.isDark, isTrue);
    final dir = Platform.environment['SCREENSHOT_DIR'];
    if (dir != null) {
      final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('settings-shot')));
      await tester.runAsync(() async {
        final png = await (await box.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
        File('$dir/lock_settings.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    // Once on, the row opens the lock's sheet, to change the apps.
    await tester.tap(find.text('قفل برنامه‌ها'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('focus-apps')), findsOneWidget);
  });

  group('support button', () {
    late _FakeUrlLauncher launcher;
    setUp(() => UrlLauncherPlatform.instance = launcher = _FakeUrlLauncher());

    Future<void> tapSupport(
      WidgetTester tester, {
      Map<String, dynamic>? contacts,
      String? serverLink,
    }) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await TokenStorage.create();
      final repository = _ProfileGraphQLRepository(storage)
        ..supportContacts = contacts
        ..supportLink = serverLink;
      await tester.pumpWidget(
        _profileTestApp(repository, const ProfileScreen()),
      );
      await tester.pumpAndSettle();
      final support = find.byKey(const ValueKey('profile-support'));
      await tester.ensureVisible(support);
      await tester.pumpAndSettle();
      expect(find.text('به‌زودی'), findsNothing);
      await tester.tap(support);
      await tester.pumpAndSettle();
    }

    testWidgets('opens the support sheet with the usernames the admin set',
        (tester) async {
      await tapSupport(tester,
          contacts: {'telegram': 'SaimoSupport', 'bale': 'SaimoBale'});
      expect(find.text('پشتیبانی سایمو'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('support-bale')));
      await tester.pumpAndSettle();
      expect(launcher.launched, ['https://ble.ir/SaimoBale']);
    });

    testWidgets('an older server\'s t.me link becomes the Telegram option',
        (tester) async {
      await tapSupport(tester, serverLink: 'https://t.me/old_support');
      expect(find.byKey(const ValueKey('support-bale')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('support-telegram')));
      await tester.pumpAndSettle();
      expect(launcher.launched, ['https://t.me/old_support']);
    });
  });

  // Premium is free for now: the row says so instead of opening the plans
  // screen (profile/index.dart keeps that route commented out).
  testWidgets('premium account row says premium is free', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repository = _ProfileGraphQLRepository(storage);

    await tester.pumpWidget(
      _profileTestApp(repository, const ProfileScreen()),
    );
    await tester.pumpAndSettle();

    final premium = find.byKey(
      const ValueKey('open-premium-subscription'),
    );
    await tester.ensureVisible(premium);
    await tester.tap(premium);
    await tester.pumpAndSettle();

    expect(find.text('اشتراک ویژه رایگان شد!'), findsOneWidget);
    expect(find.text('فعلاً اشتراک ویژه برای همه رایگانه.'), findsOneWidget);
    expect(find.byKey(const ValueKey('purchase-premium-plan')), findsNothing);
  });

  testWidgets('«آموزش سایمو» sits right above feedback and opens the lessons on the site',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final repository = _ProfileGraphQLRepository(await TokenStorage.create());
    await tester.pumpWidget(_profileTestApp(repository, const ProfileScreen()));
    await tester.pumpAndSettle();

    final learn = find.byKey(const ValueKey('open-learn'));
    final feedback = find.byKey(const ValueKey('open-feedback'));
    final settings = find.byKey(const ValueKey('open-profile-settings'));
    await tester.ensureVisible(feedback);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(settings).dy, lessThan(tester.getTopLeft(learn).dy));
    expect(tester.getTopLeft(feedback).dy - tester.getBottomLeft(learn).dy, 10);

    final launcher = _FakeUrlLauncher();
    UrlLauncherPlatform.instance = launcher;
    await tester.tap(learn);
    await tester.pumpAndSettle();
    expect(launcher.launched, ['https://saimo.app/learn']);
  });

  testWidgets('«اهداف من» in the account menu opens the goals page', (tester) async {
    if (const String.fromEnvironment('SHOT_DIR').isNotEmpty) await loadAppFonts();
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repository = _ProfileGraphQLRepository(storage);

    await tester.pumpWidget(_profileTestApp(repository, const ProfileScreen()));
    await tester.pumpAndSettle();

    final goals = find.byKey(const ValueKey('open-goals'));
    await tester.ensureVisible(goals);
    const shotDir = String.fromEnvironment('SHOT_DIR');
    if (shotDir.isNotEmpty) {
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      File('$shotDir/profile-goals.png').writeAsBytesSync(bytes!);
    }
    expect(find.text('اهداف من'), findsOneWidget);
    await tester.tap(goals);
    await tester.pumpAndSettle();
    expect(find.byType(GoalScreen), findsOneWidget);
  });

  testWidgets('reopening profile reuses the session-cached getMe response',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repository = _ProfileGraphQLRepository(storage);
    final profileCubit = ProfileCubit(repository);
    addTearDown(profileCubit.close);

    Widget buildApp(Widget home) {
      return RepositoryProvider<GraphQLRepository>.value(
        value: repository,
        child: MultiBlocProvider(
          providers: [
            BlocProvider<ProfileCubit>.value(value: profileCubit),
            BlocProvider(
              create: (_) => DashboardCubit(DashboardRepository(repository)),
            ),
          ],
          child: MaterialApp(home: home),
        ),
      );
    }

    await tester.pumpWidget(buildApp(const ProfileScreen()));
    await tester.pumpAndSettle();
    expect(repository.getProfileRequestCount, 1);
    expect(find.text('علی رضایی'), findsOneWidget);

    await tester.pumpWidget(buildApp(const SizedBox.shrink()));
    await tester.pump();
    await tester.pumpWidget(buildApp(const ProfileScreen()));
    await tester.pumpAndSettle();

    expect(repository.getProfileRequestCount, 1);
    expect(find.text('علی رضایی'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('profile-loading-shimmer')),
      findsNothing,
    );
  });

  testWidgets('pulling down refreshes getMe and replaces the cached profile',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repository = _RefreshableProfileGraphQLRepository(storage);

    await tester.pumpWidget(
      _profileTestApp(repository, const ProfileScreen()),
    );
    await tester.pumpAndSettle();
    expect(repository.getProfileRequestCount, 1);
    expect(find.text('علی رضایی'), findsOneWidget);

    repository.delayNextProfile();
    repository.profileFullName = 'پروفایل بروزشده';
    final refreshIndicator = tester.state<RefreshIndicatorState>(
      find.byKey(const ValueKey('profile-pull-to-refresh')),
    );
    unawaited(refreshIndicator.show());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();

    expect(repository.getProfileRequestCount, 2);
    // A refresh keeps the loaded profile on screen.
    expect(
      find.byKey(const ValueKey('profile-loading-shimmer')),
      findsNothing,
    );
    expect(find.text('علی رضایی'), findsOneWidget);

    repository.completeNextProfile();
    await tester.pumpAndSettle();

    expect(repository.getProfileRequestCount, 2);
    expect(
      find.byKey(const ValueKey('profile-loading-shimmer')),
      findsNothing,
    );
    expect(find.text('پروفایل بروزشده'), findsOneWidget);
  });

  testWidgets(
      'in the tabs, back and leaving the tab both return to the profile',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final repository =
        _ProfileGraphQLRepository(await TokenStorage.create());

    await tester.pumpWidget(_profileTestApp(
      repository,
      const AppTabsShell(
        initialIndex: 4,
        tabs: [
          Text('tab 0'),
          Text('tab 1'),
          Text('tab 2'),
          Text('tab 3'),
          ProfileScreen(),
        ],
      ),
    ));
    await tester.pumpAndSettle();

    final accountDetails = find.byKey(const ValueKey('open-account-details'));
    final detailsSection = find.byKey(const ValueKey('open-profile-edit-sheet'));
    Future<void> openDetails() async {
      await tester.ensureVisible(accountDetails);
      await tester.pumpAndSettle();
      await tester.tap(accountDetails);
      await tester.pumpAndSettle();
      expect(detailsSection, findsOneWidget);
    }

    // Back from a section goes to the profile, not to the home tab.
    await openDetails();
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pumpAndSettle();
    expect(detailsSection, findsNothing);
    expect(accountDetails, findsOneWidget);
    expect(find.text('tab 0'), findsNothing);

    // Leaving for another tab and coming back starts at the profile.
    await openDetails();
    final shell = tester.element(find.byType(ProfileScreen));
    AppTabsShell.select(shell, 1);
    await tester.pumpAndSettle();
    expect(find.text('tab 1'), findsOneWidget);
    AppTabsShell.select(shell, 4);
    await tester.pumpAndSettle();
    expect(detailsSection, findsNothing);
    expect(accountDetails, findsOneWidget);
  });

  testWidgets('reselecting the profile tab refreshes getMe and its cache',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repository = _RefreshableProfileGraphQLRepository(storage);

    await tester.pumpWidget(
      _profileTestApp(repository, const ProfileScreen()),
    );
    await tester.pumpAndSettle();
    expect(repository.getProfileRequestCount, 1);

    repository.delayNextProfile();
    repository.profileFullName = 'اطلاعات جدید';
    final profileTab = find.descendant(
      of: find.byType(AppBottomNavigationBar),
      matching: find.byKey(const ValueKey('nav-item-4')),
    );
    expect(profileTab, findsOneWidget);
    await tester.tap(
      profileTab,
    );
    await tester.pump();

    expect(repository.getProfileRequestCount, 2);
    // A refresh keeps the loaded profile on screen.
    expect(
      find.byKey(const ValueKey('profile-loading-shimmer')),
      findsNothing,
    );
    expect(find.text('علی رضایی'), findsOneWidget);

    repository.completeNextProfile();
    await tester.pumpAndSettle();

    expect(repository.getProfileRequestCount, 2);
    expect(
      find.byKey(const ValueKey('profile-loading-shimmer')),
      findsNothing,
    );
    expect(find.text('اطلاعات جدید'), findsOneWidget);
  });

  testWidgets('friend profile renders request and accepted friendship states',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repository = _ProfileGraphQLRepository(storage);

    Future<void> pump(FriendshipRelation? relation) async {
      await tester.pumpWidget(
        RepositoryProvider<GraphQLRepository>.value(
          value: repository,
          child: MaterialApp(
            home: FriendProfileScreen(
              userID: 'friend-1',
              displayName: 'علیرضا یوسفی',
              initialRelation: relation,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pump(null);
    expect(find.text('درخواست دوستی'), findsOneWidget);

    await pump(FriendshipRelation.accepted);
    expect(find.text('لغو دوستی'), findsOneWidget);
  });
}

class _FakeUrlLauncher extends UrlLauncherPlatform {
  final launched = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return true;
  }
}

Widget _profileTestApp(
  GraphQLRepository repository,
  Widget home,
) {
  return RepositoryProvider<GraphQLRepository>.value(
    value: repository,
    child: MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => ProfileCubit(repository)),
        BlocProvider(
          create: (_) => DashboardCubit(DashboardRepository(repository)),
        ),
        BlocProvider(create: (_) => GoalsCubit(GoalsRepository(repository))),
      ],
      child: MaterialApp(theme: saimoTheme(), home: home),
    ),
  );
}

class _ProfileGraphQLRepository extends GraphQLRepository {
  _ProfileGraphQLRepository(TokenStorage storage)
      : super(
          Client(
            link: Link.function(
              (request, [forward]) => const Stream<Response>.empty(),
            ),
          ),
          tokenStorage: storage,
          logger: GraphQLConsoleLogger(
            endpoint: 'https://example.invalid/graphql',
          ),
        );

  int getProfileRequestCount = 0;
  String profileFullName = 'علی رضایی';
  String? supportLink;

  /// null answers like a server without supportContacts.
  Map<String, dynamic>? supportContacts;

  Map<String, dynamic> get profileResponse {
    return {
      'getMe': {
        'id': 'user-1',
        'username': 'ali_rezaei',
        'phoneNumber': '09380619195',
        'fullName': profileFullName,
        'birthDate': '2001-02-03T00:00:00.000Z',
        'studyTime': 'BETWEEN_4_AND_7',
        'major': 'MATHEMATICS',
        'simoCoins': 36,
        'score': 3,
        'isPremium': true,
      },
    };
  }

  @override
  Future<Map<String, dynamic>> rawRequest({
    required String query,
    Map<String, dynamic> variables = const {},
    bool requiresAuth = true,
  }) async {
    if (query.contains('GetProfile')) {
      getProfileRequestCount += 1;
      return profileResponse;
    }
    if (query.contains('GetUserProfile')) {
      return {
        'node': {
          'id': 'friend-1',
          'username': 'friend_user',
          'fullName': 'علیرضا یوسفی',
          'birthDate': '2001-02-03T00:00:00.000Z',
          'studyTime': 'BETWEEN_4_AND_7',
          'major': 'MATHEMATICS',
          'bio': 'دانش‌آموز رشته ریاضی',
          'simoCoins': 36,
          'score': 3,
          'isPremium': true,
          'interests': [
            {'id': 'interest-1', 'name': 'ریاضی'},
          ],
        },
      };
    }
    if (query.contains('supportContacts')) {
      final contacts = supportContacts;
      if (contacts == null) {
        throw const GraphQLRawException('Cannot query field "supportContacts"');
      }
      return {'supportContacts': contacts};
    }
    if (query.contains('SupportLink')) return {'supportLink': supportLink};
    if (query.contains('GetMeForFriends')) {
      return {
        'getMe': {
          'id': 'user-1',
          'username': 'ali_rezaei',
          'fullName': 'علی رضایی',
        },
      };
    }
    return const {};
  }
}

class _RefreshableProfileGraphQLRepository extends _ProfileGraphQLRepository {
  _RefreshableProfileGraphQLRepository(super.storage);

  Completer<Map<String, dynamic>>? _nextProfileResponse;

  void delayNextProfile() {
    _nextProfileResponse = Completer<Map<String, dynamic>>();
  }

  void completeNextProfile() {
    final response = _nextProfileResponse;
    if (response == null) return;
    _nextProfileResponse = null;
    response.complete(profileResponse);
  }

  @override
  Future<Map<String, dynamic>> rawRequest({
    required String query,
    Map<String, dynamic> variables = const {},
    bool requiresAuth = true,
  }) {
    final response = _nextProfileResponse;
    if (query.contains('GetProfile') && response != null) {
      getProfileRequestCount += 1;
      return response.future;
    }
    return super.rawRequest(
      query: query,
      variables: variables,
      requiresAuth: requiresAuth,
    );
  }
}

class _DelayedProfileGraphQLRepository extends _ProfileGraphQLRepository {
  _DelayedProfileGraphQLRepository(super.storage);

  final Completer<Map<String, dynamic>> _profileResponse = Completer();

  void completeProfile() {
    _profileResponse.complete(
      super.rawRequest(query: 'GetProfile'),
    );
  }

  @override
  Future<Map<String, dynamic>> rawRequest({
    required String query,
    Map<String, dynamic> variables = const {},
    bool requiresAuth = true,
  }) {
    if (query.contains('GetProfile')) return _profileResponse.future;
    return super.rawRequest(
      query: query,
      variables: variables,
      requiresAuth: requiresAuth,
    );
  }
}
