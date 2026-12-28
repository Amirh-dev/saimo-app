import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/widgets/desktop_frame.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart' show openPremium;
import 'package:simo_learn/presentation/screens/study_hall/study_desk_screen.dart';
import 'package:simo_learn/presentation/screens/study_hall/aquarium_screen.dart';
import 'package:simo_learn/features/study_hall/hall_sounds.dart';
import 'package:simo_learn/features/study_hall/study_hall_api.dart';
import 'package:simo_learn/presentation/screens/consultants/active_counselor_store.dart';
import 'package:simo_learn/app/routes.dart';
import 'package:simo_learn/data/activity/app_activity_reporter.dart';
import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/data/home_widgets/home_widget_snapshot.dart';
import 'package:simo_learn/data/home_widgets/home_widgets.dart';
import 'package:simo_learn/data/links/app_links.dart';
import 'package:simo_learn/data/notifications/active_chat_tracker.dart';
import 'package:simo_learn/data/notifications/call_notification.dart';
import 'package:simo_learn/data/notifications/device_token_repository.dart';
import 'package:simo_learn/data/notifications/notification_service.dart';
import 'package:simo_learn/data/notifications/push_destination.dart';
import 'package:simo_learn/data/notifications/task_reminder_service.dart';
import 'package:simo_learn/data/notifications/timer_end_notice.dart';
import 'package:simo_learn/features/announcements/announcements_repository.dart';
import 'package:simo_learn/features/calls/call_store.dart';
import 'package:simo_learn/features/calls/calls_repository.dart';
import 'package:simo_learn/features/announcements/announcements_store.dart';
import 'package:simo_learn/features/team_chat/messages_store.dart';
import 'package:simo_learn/presentation/screens/messages/messages_screen.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';
import 'package:simo_learn/features/auth/cubit/auth_cubit.dart';
import 'package:simo_learn/presentation/screens/announcements/announcements_screen.dart';
import 'package:simo_learn/features/onboarding/onboarding_store.dart';
import 'package:simo_learn/features/dashboard/cubit/dashboard_cubit.dart';
import 'package:simo_learn/features/profile/profile_cubit.dart';
import 'package:simo_learn/presentation/screens/authentication/login/index.dart';
import 'package:simo_learn/presentation/screens/authentication/otp_code/index.dart';
import 'package:simo_learn/presentation/screens/authentication/register/index.dart';
import 'package:simo_learn/presentation/screens/calls/call_host.dart';
import 'package:simo_learn/presentation/screens/calls/call_layer.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/voice_player.dart';
import 'package:simo_learn/presentation/screens/chat/chat_models.dart';
import 'package:simo_learn/presentation/screens/chat/chat_repository.dart';
import 'package:simo_learn/presentation/screens/chat/inbox_subscription_client.dart';
import 'package:simo_learn/presentation/screens/chat/index.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';
import 'package:simo_learn/presentation/screens/consultants/counseling_checkout.dart';
import 'package:simo_learn/presentation/screens/consultants/counseling_screen.dart';
import 'package:simo_learn/presentation/screens/consultants/student_alert_store.dart';
import 'package:simo_learn/presentation/screens/consultants/payment_return.dart';
import 'package:simo_learn/presentation/screens/dashboard/index.dart';
import 'package:simo_learn/presentation/screens/dashboard/live_tasks.dart';
import 'package:simo_learn/presentation/screens/profile/index.dart';
import 'package:simo_learn/presentation/screens/goals/index.dart';
import 'package:simo_learn/presentation/screens/statistics/index.dart';
import 'package:simo_learn/features/focus/focus_mode.dart';
import 'package:simo_learn/presentation/screens/tasks/simo_guard.dart';
import 'package:simo_learn/presentation/screens/tasks/add_task/index.dart';
import 'package:simo_learn/presentation/screens/tasks/task_alarm_screen.dart';
import 'package:simo_learn/presentation/screens/tasks/task_report_prompt.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_banner.dart';
import 'package:simo_learn/presentation/widgets/app_page_transitions.dart';
import 'package:simo_learn/presentation/widgets/app_update_banner.dart';
import 'package:simo_learn/presentation/widgets/store_update_gate.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:simo_learn/utils/app_theme.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return _LiveInboxConnector(
      child: BlocListener<AuthCubit, AuthState>(
        listenWhen: _shouldHandleRootAuthState,
        listener: (context, state) {
          if (state is AuthUnauthenticated) {
            context.read<ProfileCubit>().reset();
            context.read<DashboardCubit>().reset();
            unawaited(HomeWidgets.instance.clear());
            ActiveCounselorStore.instance.clear();
            StudentAlertStore.instance.clear();
            AnnouncementsStore.instance.clear();
            MessagesStore.instance.clear();
            NotesStore.instance.clear();
            CallStore.instance.clear();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final navigator = _rootNavigatorKey.currentState;
              if (navigator == null) return;
              navigator.pushAndRemoveUntil<void>(
                PageRouteBuilder<void>(
                  pageBuilder: (_, __, ___) => const _AuthGate(),
                  settings: const RouteSettings(name: Routes.initialRoute),
                  transitionDuration: Duration.zero,
                  reverseTransitionDuration: Duration.zero,
                ),
                (_) => false,
              );
            });
            return;
          }

          WidgetsBinding.instance.addPostFrameCallback((_) {
            final overlayContext =
                _rootNavigatorKey.currentState?.overlay?.context;
            if (overlayContext == null) return;
            showReToast(
              overlayContext,
              'با موفقیت وارد حسابت شدی',
              ReToastType.success,
            );
          });
        },
        child: AppThemeScope(
          builder: (_) => MaterialApp(
          // A theme change repaints at once; see AppThemeScope.
          themeAnimationDuration: Duration.zero,
          supportedLocales: const [
            Locale("fa", "IR"),
            Locale("en", "US"),
          ],
          localizationsDelegates: const [
            PersianMaterialLocalizations.delegate,
            PersianCupertinoLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          navigatorKey: _rootNavigatorKey,
          navigatorObservers: [TaskTimerBannerRouteObserver(), CallHosts.instance],
          builder: (context, child) {
            // Pin the direction: left alone it follows the browser/device
            // language, and a Persian one mirrors every screen laid out by
            // hand (the header put the counselor button on the right). RTL
            // screens wrap themselves in their own Directionality.
            return DesktopFrame(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Stack(
                  children: [
                    CallLayer(
                      store: CallStore.instance,
                      child: Stack(
                        children: [
                          child ?? const SizedBox.shrink(),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: TaskTimerBanner(navigatorKey: _rootNavigatorKey),
                          ),
                          TaskReportPrompt(navigatorKey: _rootNavigatorKey),
                          SimoGuardNotice(navigatorKey: _rootNavigatorKey),
                        ],
                      ),
                    ),
                    // Web only: a newer release is out and this tab is on the old
                    // one.
                    const Align(
                      alignment: Alignment.topCenter,
                      child: AppUpdateBanner(),
                    ),
                    // Android and iOS: this version must be updated first.
                    const StoreUpdateGate(),
                  ],
                ),
              ),
            );
          },
          scrollBehavior: const AppScrollBehavior(),
          title: AppStrings.appName,
          debugShowCheckedModeBanner: false,
          theme: saimoTheme(),
          home: const _AuthGate(),
          ),
        ),
      ),
    );
  }
}

/// The Material theme of the light or dark look that is on now.
ThemeData saimoTheme() => ThemeData(
  // A seeded scheme turns the brand orange into a muddy brown and
  // tints surfaces pink, and every widget left on its defaults
  // (cursor, selection handles, dialogs, pickers) picks that up.
  // Pin the app's own colors instead.
  colorScheme: ColorScheme.fromSeed(
    brightness: AppTheme.instance.isDark ? Brightness.dark : Brightness.light,
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondary: AppColors.inverse,
    onSecondary: Colors.white,
    surface: AppColors.whiteSec,
    onSurface: AppColors.black1,
    onSurfaceVariant: AppColors.gray,
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: AppColors.whiteSec,
    surfaceContainerLow: AppColors.white,
    surfaceContainer: AppColors.gray1,
    surfaceContainerHigh: AppColors.gray1,
    surfaceContainerHighest: AppColors.gray2,
    outline: AppColors.dark5Color,
    outlineVariant: AppColors.gray2,
    error: AppColors.errorColor,
  ),
  fontFamily: AppFonts.iranSansVar,
  useMaterial3: true,
  textSelectionTheme: TextSelectionThemeData(
    cursorColor: AppColors.primary,
    selectionHandleColor: AppColors.primary,
    selectionColor: AppColors.primary.withValues(alpha: 0.22),
  ),
  // Spinners stay neutral.
  progressIndicatorTheme:
      const ProgressIndicatorThemeData(color: AppColors.black1),
  pageTransitionsTheme: kAppPageTransitionsTheme,
);

bool _shouldHandleRootAuthState(AuthState previous, AuthState state) {
  if (state is AuthAuthenticated && state.action == AuthAction.login) {
    return true;
  }

  if (state is! AuthUnauthenticated) return false;
  if (previous is AuthInitial) return false;
  if (previous is AuthUnauthenticated) return false;
  return previous is! AuthLoading || previous.action != AuthAction.checkStatus;
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      buildWhen: _shouldBuildAuthShell,
      builder: (context, state) {
        if (state is AuthInitial ||
            (state is AuthLoading && state.action == AuthAction.checkStatus)) {
          // Shown while the saved session is checked (token refresh and
          // profile load), before the first screen is known.
          return const Scaffold(
            backgroundColor: AppColors.gray1,
            body: Center(child: CircularProgressIndicator.adaptive()),
          );
        }

        if (state is OtpSent) {
          return OTPCodeScreen(
            phoneNumber: state.phoneNumber,
            isRegistered: state.isRegistered,
          );
        }

        if (state is AuthAuthenticated) {
          return const AppTabsShell();
        }

        if (state is AuthNeedsRegistration) {
          return RegisterScreen(
            phoneNumber: state.phoneNumber,
            completeProfileOnly: state.completeProfileOnly,
          );
        }

        return const LoginScreen();
      },
    );
  }

  bool _shouldBuildAuthShell(AuthState previous, AuthState state) {
    if (state is AuthNeedsRegistration) {
      return true;
    }

    if (state is OtpSent || state is AuthAuthenticated) {
      return true;
    }

    if (state is AuthFailure) {
      return false;
    }

    if (state is AuthLoading) {
      return switch (state.action) {
        AuthAction.sendOtp ||
        AuthAction.verifyOtp ||
        AuthAction.login ||
        AuthAction.register =>
          false,
        AuthAction.refresh || AuthAction.logout => false,
        AuthAction.checkStatus => true,
      };
    }

    return state is AuthInitial || state is AuthUnauthenticated;
  }
}

class _LiveInboxConnector extends StatefulWidget {
  const _LiveInboxConnector({required this.child});

  final Widget child;

  @override
  State<_LiveInboxConnector> createState() => _LiveInboxConnectorState();
}

class _LiveInboxConnectorState extends State<_LiveInboxConnector>
    with WidgetsBindingObserver {
  late final AuthCubit _authCubit;
  late final InboxSubscriptionClient _inboxClient;
  late final ChatRepository _chatRepository;
  late final DeviceTokenRepository _deviceTokenRepository;
  late final ConsultantRepository _consultantRepository;
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<InboxEvent>? _inboxEventSubscription;
  StreamSubscription<InboxConnectionStatus>? _inboxStatusSubscription;
  bool _isAuthenticated = false;
  String? _registeredToken;

  /// A return from the payment result page that arrived before login.
  PaymentReturn? _pendingPaymentReturn;

  /// A home-screen widget tapped before login.
  HomeWidgetLink? _pendingWidgetLink;

  /// When task alarms were last rebuilt from the server.
  DateTime? _lastAlarmSync;

  /// Whether the alarm page is showing, so a second tap does not stack one.
  bool _alarmOpen = false;

  /// The call as it was at its last change, see [_onCallChanged].
  bool _inCall = false;
  bool _callFullScreen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authCubit = context.read<AuthCubit>();
    _inboxClient = context.read<InboxSubscriptionClient>();
    final graphql = context.read<GraphQLRepository>();
    _chatRepository = ChatRepository(graphql);
    _deviceTokenRepository = DeviceTokenRepository(graphql);
    _consultantRepository = ConsultantRepository(graphql);
    // Tapping a notification (from any app state) opens what it is about.
    NotificationService.instance.onOpen = _openFromNotification;
    // A timer running out: a chime in the app, a notification outside it.
    TimerEndNotice.instance.attach();
    // Do Not Disturb and locked apps while a timer or an exam runs. After
    // the notice: at time-up the sound comes back before anything rings.
    unawaited(FocusMode.instance.attach());
    // Register this device's FCM token with the backend so the server can push
    // to it. Fires on first token fetch and on every refresh; registration only
    // succeeds once authenticated, so [_handleAuthState] also retries on login.
    NotificationService.instance.onToken = _registerDeviceToken;
    // A message from the team arrived while open: update the bell and the
    // home row.
    NotificationService.instance.onAnnouncement =
        () => unawaited(AnnouncementsStore.instance.refresh(force: true));
    NotificationService.instance.onCall = () => unawaited(CallStore.instance.refresh());
    CallStore.instance.addListener(_onCallChanged);
    // Surface a notification for every new message that arrives over the live
    // socket while the user is not reading that exact conversation.
    _inboxEventSubscription = _inboxClient.events.listen(_handleInboxEvent);
    // Calls that started or ended while the live connection was down.
    _inboxStatusSubscription = _inboxClient.status.distinct().listen((status) {
      if (status == InboxConnectionStatus.connected) unawaited(CallStore.instance.refresh());
    });
    _handleAuthState(_authCubit.state);
    _authSubscription = _authCubit.stream.listen(_handleAuthState);
    // "بازگشت به اپلیکیشن" on the payment result page opens the app here.
    AppLinks.instance.listen(_openLink);
    HomeWidgets.instance.attach(context.read<DashboardCubit>());
    // Tabs shown, for the admin panel's usage figures.
    AppActivityReporter.instance?.currentScreen = _currentTabKey;
    AppTabsShell.selectedTab.addListener(_reportTabView);
  }

  /// In [AppTabsShell] order. Index 2 was the goals tab before the backpack
  /// replaced it; the admin panel still labels old `goals` rows.
  static const List<String> _tabKeys = [
    'home',
    'tasks',
    'notes',
    'statistics',
    'profile',
  ];

  String? _currentTabKey() {
    final index = AppTabsShell.selectedTab.value;
    return index >= 0 && index < _tabKeys.length ? _tabKeys[index] : null;
  }

  void _reportTabView() {
    final key = _currentTabKey();
    if (key == null) return;
    AppActivityReporter.instance?.screenViewed(key);
    if (_isAuthenticated) AppAnalytics.instance.screen(key);
  }

  @override
  void dispose() {
    AppTabsShell.selectedTab.removeListener(_reportTabView);
    CallStore.instance.removeListener(_onCallChanged);
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    _inboxEventSubscription?.cancel();
    _inboxStatusSubscription?.cancel();
    unawaited(_inboxClient.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ActiveChatTracker.instance.appInForeground =
        state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed && _isAuthenticated) {
      unawaited(_inboxClient.connect(force: true));
      CallStore.instance.resumed();
      final lastSync = _lastAlarmSync;
      if (lastSync == null ||
          DateTime.now().difference(lastSync) > const Duration(minutes: 15)) {
        _lastAlarmSync = DateTime.now();
        unawaited(TaskReminderService.instance.sync());
      }
      unawaited(AnnouncementsStore.instance.refresh());
      unawaited(MessagesStore.instance.refresh());
      unawaited(NotesStore.instance.refresh());
    }
  }

  void _onCallChanged() {
    final store = CallStore.instance;
    final inCall = switch (store.stage) {
      CallStage.incoming || CallStage.connecting || CallStage.talking || CallStage.returning => true,
      _ => false,
    };
    if (inCall != _inCall) {
      _inCall = inCall;
      unawaited(HallSoundMixer.shared.hush(inCall));
      if (inCall) unawaited(ChatVoicePlayer.instance.stop());
    }
    // A call may open over the lock screen; the rest of the app must not.
    if (_callFullScreen && !store.expanded) {
      unawaited(TaskReminderService.instance.releaseLockScreen());
    }
    _callFullScreen = store.expanded;
  }

  /// The ringing notification, or one of its buttons, was tapped.
  Future<void> _openCall(Map<String, String> data) async {
    final store = CallStore.instance;
    await store.refresh();
    if (store.call?.id != data['callID'] || store.stage != CallStage.incoming) return;
    switch (data['action']) {
      case kCallActionAnswer:
        await store.answer();
      case kCallActionRefuse:
        await store.end();
      default:
        store.open();
    }
  }

  /// Back leaves the full-screen call for its island; the call goes on.
  @override
  Future<bool> didPopRoute() async => CallStore.instance.minimize();

  void _handleInboxEvent(InboxEvent event) {
    if (event case CallUpdatedInboxEvent(:final call)) {
      CallStore.instance.follow(call);
      return;
    }
    if (event case MessageEditedInboxEvent(:final message)) {
      MessagesStore.instance.applyEdit(chatID: message.chatID, messageID: message.id, text: message.content);
      return;
    }
    if (event is! NewMessageInboxEvent) return;
    final message = event.message;
    // The header's unread count and «پیام‌ها»: updated here from the event;
    // the whole list is fetched only for a chat it does not have yet.
    final tracker = ActiveChatTracker.instance;
    final me = tracker.currentUserID;
    final applied = me != null &&
        MessagesStore.instance.applyNewMessage(
          chatID: message.chatID,
          messageID: message.id,
          senderID: message.senderID,
          text: message.content,
          at: DateTime.tryParse(message.createdAt)?.toLocal() ?? DateTime.now(),
          fromMe: message.senderID == me,
          viewing: tracker.openConversationUserID == message.senderID,
        );
    if (!applied) unawaited(MessagesStore.instance.refresh(force: true));
    if (message.content.trim().isEmpty) return;
    if (!ActiveChatTracker.instance.shouldNotifyForMessageFrom(
      message.senderID,
    )) {
      return;
    }
    // In the background the server's FCM push shows this message; the socket
    // only covers it when this device has no push.
    if (!ActiveChatTracker.instance.appInForeground &&
        NotificationService.instance.pushAvailable) {
      return;
    }

    final senderName =
        ActiveChatTracker.instance.displayNameFor(message.senderID);
    unawaited(
      NotificationService.instance.showMessageNotification(
        title: senderName ?? 'پیام جدید',
        body: message.content,
        senderID: message.senderID,
        chatID: message.chatID,
        messageID: message.id,
      ),
    );
  }

  void _openFromNotification(Map<String, String> data) {
    // Only navigate once logged in; otherwise stash the tap and open it after
    // login (also covers a cold launch where the UI isn't mounted yet).
    if (!_isAuthenticated) {
      NotificationService.instance.setPendingOpen(data);
      return;
    }

    if (isCallPush(data)) {
      unawaited(_openCall(data));
      return;
    }

    // Defer to the next frame so the root navigator is guaranteed mounted
    // (matters on cold launch, when this runs before the first build).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = _rootNavigatorKey.currentState;
      if (navigator == null) {
        NotificationService.instance.setPendingOpen(data);
        return;
      }
      final destination = pushDestination(data);
      AppAnalytics.instance.notificationOpened(
        type: data['type'],
        kind: data['kind'],
        destination: destination.name,
      );
      switch (destination) {
        case PushDestination.friends:
          ProfileScreen.requestedSection.value = ProfileContentSection.friends;
          AppTabsShell.select(navigator.context, AppTabsShell.profile);
        case PushDestination.paymentResult:
          unawaited(
            _showPaymentReturn(PaymentReturn(attemptID: data['attemptID'])),
          );
        case PushDestination.announcements:
          final id = data['announcementID'];
          if (id != null && id.isNotEmpty) {
            AnnouncementsStore.instance.reportOpened(id, AnnouncementVia.push);
          }
          AppTabsShell.select(navigator.context, AppTabsShell.home);
          // The team's messages live in its chat.
          navigator.push<void>(
            MaterialPageRoute<void>(builder: (_) => const TeamChatScreen()),
          );
        case PushDestination.home:
          AppTabsShell.select(navigator.context, AppTabsShell.home);
        case PushDestination.review:
          // Today's cards, on top of the backpack tab.
          AppTabsShell.select(navigator.context, AppTabsShell.notes);
          navigator.push<void>(
            MaterialPageRoute<void>(builder: (_) => const ReviewScreen()),
          );
        case PushDestination.aquarium:
          AppTabsShell.select(navigator.context, AppTabsShell.home);
          navigator.push<void>(
            MaterialPageRoute<void>(
              builder: (_) => AquariumScreen(
                repository: StudyHallRepository(
                  navigator.context.read<GraphQLRepository>(),
                ),
              ),
            ),
          );
        case PushDestination.premium:
          AppTabsShell.select(navigator.context, AppTabsShell.home);
          unawaited(openPremium(navigator.context, source: 'push'));
        case PushDestination.tasks:
          AppTabsShell.select(navigator.context, AppTabsShell.tasks);
        case PushDestination.taskAlarm:
          final alarm = TaskAlarm.fromData(data);
          if (alarm != null) _openTaskAlarm(navigator, alarm, data['action']);
        case PushDestination.counselors:
          AppTabsShell.select(navigator.context, AppTabsShell.home);
          navigator.push<void>(
            MaterialPageRoute<void>(
                builder: (_) => const CounselingScreen()),
          );
        case PushDestination.chat:
          // A chat message. Push the inbox with an auto-open target. The
          // conversation opens on top of the inbox, so back goes room, inbox,
          // then home.
          final senderID = data['senderID'];
          unawaited(MessagesStore.instance.isTeam(senderID).then((team) {
            navigator.push<void>(
              MaterialPageRoute<void>(
                builder: (_) => team
                    ? const TeamChatScreen()
                    : ChatScreen(
                        initialChatUserID: (senderID != null && senderID.isNotEmpty)
                            ? senderID
                            : null,
                      ),
              ),
            );
          }));
      }
    });
  }

  /// A task alarm rang and was tapped (or opened itself full screen). The
  /// notification's «شروع» button skips the page.
  void _openTaskAlarm(
      NavigatorState navigator, TaskAlarm alarm, String? action) {
    final reminders = TaskReminderService.instance;

    void start() {
      unawaited(reminders.silence(alarm.taskId));
      unawaited(reminders.releaseLockScreen());
      if (alarm.timed) {
        unawaited(_openWidgetLink(HomeWidgetLink(taskId: alarm.taskId)));
      } else {
        AppTabsShell.select(navigator.context, AppTabsShell.tasks);
      }
    }

    if (action == kAlarmActionStart) {
      AppAnalytics.instance.alarmAnswered('start');
      start();
      return;
    }
    if (_alarmOpen) return;
    _alarmOpen = true;

    void close() {
      unawaited(reminders.releaseLockScreen());
      if (navigator.canPop()) navigator.pop();
    }

    unawaited(navigator
        .push<void>(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => PopScope(
              // Back silences it, like ✕.
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) unawaited(reminders.silence(alarm.taskId));
              },
              child: TaskAlarmScreen(
                title: alarm.title,
                at: alarm.at,
                tagName: alarm.tagName,
                minutes: alarm.timed ? alarm.minutes : null,
                onStart: () {
                  AppAnalytics.instance.alarmAnswered('start');
                  close();
                  start();
                },
                onSnooze: () {
                  AppAnalytics.instance.alarmAnswered('snooze');
                  unawaited(reminders.snooze(alarm));
                  close();
                },
                onDismiss: () {
                  AppAnalytics.instance.alarmAnswered('dismiss');
                  unawaited(reminders.silence(alarm.taskId));
                  close();
                },
              ),
            ),
          ),
        )
        .whenComplete(() => _alarmOpen = false));
  }

  void _openLink(Uri link) {
    final widgetLink = HomeWidgetLink.fromLink(link);
    if (widgetLink != null) {
      if (!_isAuthenticated) {
        _pendingWidgetLink = widgetLink;
        return;
      }
      unawaited(_openWidgetLink(widgetLink));
      return;
    }
    final payment = PaymentReturn.fromLink(link);
    if (payment == null) return;
    if (!_isAuthenticated) {
      _pendingPaymentReturn = payment;
      return;
    }
    unawaited(_showPaymentReturn(payment));
  }

  /// A tap on a home-screen widget: the home tab, and for a task row that
  /// is not done yet, its timer, as tapping it on the home tab does; the
  /// «+» button opens the new-task form.
  Future<void> _openWidgetLink(HomeWidgetLink link) async {
    final cubit = context.read<DashboardCubit>();
    await WidgetsBinding.instance.endOfFrame;
    final navigator = _rootNavigatorKey.currentState;
    if (navigator == null || !mounted) return;
    AppTabsShell.select(navigator.context, AppTabsShell.home);
    AppAnalytics.instance.widgetOpened(link.addTask ? 'add' : 'task');

    if (link.addTask) {
      unawaited(navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AddTimedTaskScreen(onBack: cubit.load),
        ),
      ));
      return;
    }

    final taskId = link.taskId;
    if (taskId == null) return;
    final timer = TaskTimerService.instance;
    if (timer.isTimerScreenOpen && timer.isActive(taskId)) return;
    var tasks = cubit.state.tasks;
    // Opened from a closed app: today's tasks are still loading.
    tasks ??= await cubit.stream
        .map((state) => state.tasks)
        .firstWhere((tasks) => tasks != null)
        .timeout(const Duration(seconds: 15), onTimeout: () => null);
    if (tasks == null || !mounted) return;
    final live = liveTodayTasks(tasks, timer);
    final matches = live.where((task) => task.id == taskId && !task.isDone);
    if (matches.isEmpty) return;
    final task = matches.first;
    final current = _rootNavigatorKey.currentState;
    if (current == null) return;
    unawaited(current.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => StudyDeskScreen(task: task.toMap(), onPop: () {}),
      ),
    ));
  }

  /// The purchase was finished in a browser, outside the app's own checkout:
  /// refresh the counselor and say how the payment ended, as the server
  /// records it.
  Future<void> _showPaymentReturn(PaymentReturn payment) async {
    unawaited(
      ActiveCounselorStore.instance.refresh(_consultantRepository, force: true),
    );
    final attemptID = payment.attemptID;
    if (attemptID == null) return;
    final String status;
    try {
      status = await _consultantRepository.fetchPaymentAttemptStatus(attemptID);
    } catch (_) {
      // Offline, or not this student's attempt: the refresh above still
      // shows a new counselor.
      return;
    }
    CounselingCheckout.reportReturnedPayment(attemptID, status);
    final notice = paymentReturnNotice(status);
    final overlayContext = _rootNavigatorKey.currentState?.overlay?.context;
    if (notice == null || overlayContext == null || !overlayContext.mounted) {
      return;
    }
    showReToast(overlayContext, notice.message, notice.type);
  }

  Future<void> _resolveCurrentUser() async {
    if (ActiveChatTracker.instance.currentUserID != null) return;
    try {
      final userID = await _chatRepository.getCurrentUserID();
      ActiveChatTracker.instance.currentUserID = userID;
    } catch (_) {
      // Best-effort; self-message filtering also happens on the chat screen.
    }
  }

  void _handleAuthState(AuthState state) {
    if (state is AuthAuthenticated) {
      final wasAuthenticated = _isAuthenticated;
      _isAuthenticated = true;
      unawaited(AppActivityReporter.instance?.setSignedIn(true));
      _reportSignIn(state, wasAuthenticated: wasAuthenticated);
      // A brand-new account gets the first-steps guide.
      if (state.action == AuthAction.register) OnboardingStore.instance.start();
      unawaited(_resolveCurrentUser());
      // Task alarms come from the server's schedule, so tasks planned
      // elsewhere (a counselor, another phone) ring here too.
      TaskReminderService.instance.attach(context.read<GraphQLRepository>());
      _lastAlarmSync = DateTime.now();
      unawaited(TaskReminderService.instance.sync());
      // The bell's count and the home message row.
      AnnouncementsStore.instance
        ..attach(AnnouncementsRepository(context.read<GraphQLRepository>()))
        ..refresh(force: true);
      // Chats and the team chat, for the header button and «پیام‌ها».
      MessagesStore.instance
        ..attach(MessagesRepository(context.read<GraphQLRepository>()))
        ..refresh(force: true);
      // The Leitner box summary for the home card and the notes tab.
      NotesStore.instance
        ..attach(NotesRepository(context.read<GraphQLRepository>()),
            own: OwnNotesRepository(context.read<GraphQLRepository>()))
        ..refresh(force: true);
      CallStore.instance.attach(CallsRepository(context.read<GraphQLRepository>()));
      // The FCM token may have been fetched before login (when registration was
      // skipped for lack of auth); register it now that we're authenticated.
      final token = NotificationService.instance.currentToken;
      if (token != null) unawaited(_registerDeviceToken(token));
      // A notification tapped before login (or from a cold launch) is opened
      // now that we're authenticated and can navigate.
      NotificationService.instance.consumePendingOpen(_openFromNotification);
      final payment = _pendingPaymentReturn;
      _pendingPaymentReturn = null;
      if (payment != null) unawaited(_showPaymentReturn(payment));
      final widgetLink = _pendingWidgetLink;
      _pendingWidgetLink = null;
      if (widgetLink != null) unawaited(_openWidgetLink(widgetLink));
      unawaited(
          _inboxClient.connect(force: state.action == AuthAction.refresh));
      return;
    }

    // Logout is the last moment the access token is still valid, so drop this
    // device's push registration before the session is torn down.
    if (state is AuthLoading && state.action == AuthAction.logout) {
      unawaited(_unregisterDeviceToken());
      unawaited(TaskReminderService.instance.detach());
      OnboardingStore.instance.reset();
      // The next account on this device must not inherit this one's traits.
      AppAnalytics.instance
        ..setUser(null)
        ..studentTraits(major: '', studyTime: '')
        ..setProperty('has_counselor', null);
    }

    if (_shouldDisconnectForAuthState(state)) {
      _isAuthenticated = false;
      // On logout this sends what is pending while the token still works.
      unawaited(AppActivityReporter.instance?.setSignedIn(false));
      unawaited(_inboxClient.disconnect());
    }
  }

  /// Ties analytics to the account and counts a sign-in or a new account.
  /// A saved session reopening the app (or a token refresh) is neither.
  void _reportSignIn(AuthAuthenticated state, {required bool wasAuthenticated}) {
    final analytics = AppAnalytics.instance;
    if (state.userId.isNotEmpty) analytics.setUser(state.userId);
    if (wasAuthenticated) return;
    switch (state.action) {
      case AuthAction.register:
        analytics.signUp();
      case AuthAction.login:
        analytics.login();
      default:
        break;
    }
    final tab = _currentTabKey();
    if (tab != null) analytics.screen(tab);
  }

  /// Sends the FCM token to the backend. No-op until authenticated (login
  /// retries via [_handleAuthState]) and when the token is already registered.
  Future<void> _registerDeviceToken(String token) async {
    if (!_isAuthenticated || token.isEmpty || token == _registeredToken) return;
    try {
      final accepted = await _deviceTokenRepository.register(token);
      if (accepted) _registeredToken = token;
    } catch (_) {
      // Best-effort: a failed registration just means no push on this device
      // until the next token refresh or login retries it.
    }
  }

  Future<void> _unregisterDeviceToken() async {
    final token = _registeredToken ?? NotificationService.instance.currentToken;
    if (token == null || token.isEmpty) return;
    _registeredToken = null;
    try {
      await _deviceTokenRepository.unregister(token);
    } catch (_) {
      // Best-effort; on failure the server prunes stale tokens on push failure.
    }
  }

  bool _shouldDisconnectForAuthState(AuthState state) {
    return state is AuthUnauthenticated ||
        state is AuthInitial ||
        state is AuthNeedsRegistration ||
        (state is AuthLoading && state.action == AuthAction.logout);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
