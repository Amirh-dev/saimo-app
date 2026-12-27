export 'package:simo_learn/app/app.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simo_learn/features/premium/premium_repository.dart';
import 'package:simo_learn/features/premium/premium_state.dart';
import 'package:simo_learn/app/app.dart';
import 'package:simo_learn/utils/app_theme.dart';
import 'package:simo_learn/data/activity/app_activity_reporter.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/data/analytics/firebase_analytics_backend.dart';
import 'package:simo_learn/data/activity/error_reporting.dart';
import 'package:simo_learn/data/app_update/app_update_check.dart';
import 'package:simo_learn/data/app_update/store_update_check.dart';
import 'package:simo_learn/data/app_update/store_update_setup.dart';
import 'package:simo_learn/data/install/home_screen_install.dart';
import 'package:simo_learn/core/global/global_data.dart';
import 'package:simo_learn/core/global/global_data_repository.dart';
import 'package:simo_learn/features/statistics/cubit/statistics_cubit.dart';
import 'package:simo_learn/features/statistics/statistics_repository.dart';

import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'data/auth/token_storage.dart';
import 'data/notifications/notification_service.dart';
import 'data/graphql/ferry_client.dart';
import 'data/graphql/graphql_console_logger.dart';
import 'data/graphql/graphql_endpoints.dart';
import 'data/graphql/graphql_repository.dart';

import 'features/auth/cubit/auth_cubit.dart';

import 'features/dashboard/cubit/dashboard_cubit.dart';
import 'features/dashboard/dashboard_repository.dart';

import 'features/profile/profile_cubit.dart';

import 'presentation/screens/chat/inbox_subscription_client.dart';

import 'package:simo_learn/features/goals/cubit/goals_cubit.dart';
import 'package:simo_learn/features/goals/goals_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Push setup talks to Google, which can be slow or blocked on some
  // networks, so it runs alongside the first screen instead of before it.
  // Analytics starts with Firebase; until then its events wait in a queue,
  // and they are dropped if Firebase never starts on this run.
  var analyticsStarted = false;
  unawaited(
    NotificationService.instance
        .initialize(
          initializeFirebase: () async {
            final app = await Firebase.initializeApp(
              options: DefaultFirebaseOptions.currentPlatform,
            );
            analyticsStarted = true;
            unawaited(_startAnalytics());
            return app;
          },
        )
        .whenComplete(() {
      if (!analyticsStarted) AppAnalytics.instance.disable();
    }),
  );

  final tokenStorage = await TokenStorage.create();
  await AppTheme.instance.load();

  final ferryClient = createFerryClient(
    endpoint: GraphQLEndpoints.http,
    tokenStorage: tokenStorage,
  );

  final globalDataRepository = GlobalDataRepository(
    ferryClient,
  );

  final graphQLLogger = GraphQLConsoleLogger(
    endpoint: GraphQLEndpoints.http,
  );

  final graphQLRepository = GraphQLRepository(
    ferryClient,
    tokenStorage: tokenStorage,
    logger: graphQLLogger,
  );

  final inboxSubscriptionClient = InboxSubscriptionClient(
    graphqlRepository: graphQLRepository,
    tokenStorage: tokenStorage,
  );

  // Usage and crash reports for the admin panel. Older servers ignore them.
  final activityReporter = AppActivityReporter(
    send: (query, variables) =>
        graphQLRepository.rawRequest(query: query, variables: variables),
  );
  AppActivityReporter.instance = activityReporter;
  AppLifecycleListener(
    onShow: activityReporter.appShown,
    onHide: activityReporter.appHidden,
  );
  activityReporter.appShown();
  if (!kDebugMode) installErrorReporting(activityReporter);

  debugPrint(
    "ACCESS TOKEN: -> "
        "${tokenStorage.currentAccessToken} <-",
  );

  // Public tags are the fallback for title-based tag suggestions, read only
  // once a task form opens. Load them alongside the first screen: awaiting a
  // network call here kept the page blank until it answered.
  unawaited(
    globalDataRepository.loadParentTags().catchError((Object error) {
      debugPrint('Failed loading parent tags: $error');
    }),
  );
  // Admins rename and merge parent tags; reload them once the app is back.
  GlobalData.instance.loadParentTags = globalDataRepository.loadParentTags;
  AppLifecycleListener(onResume: GlobalData.instance.refreshParentTags);

  // Web only: watch for a newer release while this tab stays open.
  AppUpdateCheck.instance.start();
  // Android and iOS: block versions older than the server requires.
  StoreUpdateCheck.instance = createStoreUpdateCheck(graphQLRepository);
  unawaited(StoreUpdateCheck.instance?.start());
  // Premium switch and the user's premium, known before any screen opens
  // (the wardrobe's «ویژه» skins showed late).
  unawaited(PremiumState.instance.start(PremiumRepository(graphQLRepository).status));
  // Web only: the home's offer to add the app to the home screen.
  unawaited(HomeScreenInstall.instance.start());

  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(
          value: tokenStorage,
        ),
        RepositoryProvider.value(
          value: graphQLLogger,
        ),
        RepositoryProvider.value(
          value: graphQLRepository,
        ),
        RepositoryProvider.value(
          value: inboxSubscriptionClient,
        ),
        RepositoryProvider.value(
          value: ferryClient,
        ),
        RepositoryProvider.value(
          value: globalDataRepository,
        ),
        RepositoryProvider(
          create: (context) => GoalsRepository(
            context.read<GraphQLRepository>(),
          ),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) => DashboardCubit(
              DashboardRepository(
                context.read<GraphQLRepository>(),
              ),
            ),
          ),
          BlocProvider(
            create: (context) => AuthCubit(
              graphQLRepository: context.read<GraphQLRepository>(),
              tokenStorage: context.read<TokenStorage>(),
            )..checkAuthStatus(),
          ),
          BlocProvider(
            create: (context) => ProfileCubit(
              context.read<GraphQLRepository>(),
            ),
          ),
          BlocProvider(
            create: (context) => StatisticsCubit(
              StatisticsRepository(
                context.read<GraphQLRepository>(),
              ),
            ),
          ),
          BlocProvider(
            create: (context) => GoalsCubit(
              context.read<GoalsRepository>(),
            )..loadGoals(),
          ),
        ],
        child: const MyApp(),
      ),
    ),
  );
}

Future<void> _startAnalytics() async {
  try {
    AppAnalytics.instance.attach(await FirebaseAnalyticsBackend.create());
  } catch (error) {
    debugPrint('Analytics setup failed: $error');
    AppAnalytics.instance.disable();
  }
}
