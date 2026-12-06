import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/presentation/screens/study_hall/study_desk_screen.dart';
import 'package:simo_learn/features/dashboard/cubit/dashboard_cubit.dart';
import 'package:simo_learn/features/dashboard/cubit/dashboard_state.dart';
import 'package:simo_learn/features/dashboard/dashboard_repository.dart';
import 'package:simo_learn/features/onboarding/onboarding_store.dart';
import 'package:simo_learn/features/announcements/announcements_store.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/announcements/announcements_screen.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/consultants/intro_popup.dart';
import 'package:simo_learn/presentation/screens/onboarding/onboarding_widgets.dart';
import 'package:simo_learn/presentation/screens/onboarding/welcome_screen.dart';
import 'package:simo_learn/presentation/screens/dashboard/activity_widget.dart';
import 'package:simo_learn/presentation/screens/dashboard/free_study_card.dart';
import 'package:simo_learn/presentation/screens/dashboard/install_card.dart';
import 'package:simo_learn/presentation/screens/dashboard/live_tasks.dart';
import 'package:simo_learn/presentation/screens/dashboard/study_metrics.dart';
import 'package:simo_learn/presentation/screens/goals/index.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';
import 'package:simo_learn/presentation/screens/tasks/add_task/index.dart';
import 'package:simo_learn/presentation/screens/tasks/index.dart';
import 'package:simo_learn/presentation/screens/tasks/task_details_sheet.dart';
import 'package:simo_learn/presentation/screens/tasks/task_mapping.dart';
import 'package:simo_learn/presentation/screens/tasks/task_report_popup.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_repository.dart';
import 'package:simo_learn/presentation/screens/tasks/tasks_api.dart';
import 'package:simo_learn/presentation/screens/tasks/weekly/plan_sheets.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';
import 'package:simo_learn/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:simo_learn/presentation/widgets/app_exit_guard.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/user_avatar.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:simo_learn/utils/jalali_text.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with AppTabRevisit {
  Timer? _consultantPopupTimer;

  @override
  int get tabIndex => 0;

  @override
  void onTabRevisited() {
    context.read<DashboardCubit>().load();
    AnnouncementsStore.instance.refresh();
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<DashboardCubit>().load();
        _consultantPopupTimer = ConsultantIntroPopup.schedule(context);
        unawaited(_welcomeIfNew());
      }
    });
  }

  /// Right after registration: the welcome page, once. «ساختن برنامه» goes
  /// on to the tasks tab, where the hint points at the add button.
  Future<void> _welcomeIfNew() async {
    final onboarding = OnboardingStore.instance;
    await onboarding.load();
    if (!mounted || !onboarding.showWelcome) return;
    onboarding.markWelcomeSeen();
    final buildPlan = await context.to<bool>(const OnboardingWelcomeScreen());
    if (buildPlan == true && mounted) TasksScreen.openToday(context);
  }

  /// A plan, a finished task or a goal already on the server counts for the
  /// first-steps checklist too, wherever it was made.
  void _noteOnboardingProgress(DashboardState state) {
    final onboarding = OnboardingStore.instance;
    if (state.goals?.isNotEmpty ?? false) onboarding.markGoalSet();
    final tasks = state.tasks;
    if (tasks == null || tasks.isEmpty) return;
    onboarding.markPlanned();
    if (tasks.any((task) => task.isDone)) onboarding.markStudied();
  }

  @override
  void dispose() {
    _consultantPopupTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppExitGuard(
        child: BlocConsumer<DashboardCubit, DashboardState>(
          listenWhen: (previous, current) =>
              previous.tasksFetchedAt != current.tasksFetchedAt ||
              previous.goals != current.goals,
          listener: (context, state) {
            _adoptServerTimer(state.tasks);
            _noteOnboardingProgress(state);
          },
          builder: (context, state) {
            return Scaffold(
              backgroundColor: AppColors.gray1,
              bottomNavigationBar: AppBottomNavigationBar(
                currentIndex: 0,
                onTap: (index) => navigateToIndex(context, index, 0),
              ),
              body: _DashboardContent(state: state),
            );
          },
        ),
      );

  /// A timer still running on the server (say, the app was closed while it
  /// ran) becomes the app's live timer again, as the tasks tab does, so the
  /// home, the banner and the timer screen all count the same seconds. Only
  /// from a fresh server list: a cached one may be out of date.
  void _adoptServerTimer(List<DashboardTaskItem>? tasks) {
    final timer = TaskTimerService.instance;
    if (tasks == null || timer.isRunning) return;
    for (final task in tasks) {
      final startedAt = task.timerStartedAt;
      if (!task.isRunning || startedAt == null) continue;
      timer.bindRepository(
        TaskTimerRepository(context.read<GraphQLRepository>()),
      );
      timer.resumeRunning(
        taskId: task.id,
        totalSeconds: task.maxDuration * 60,
        elapsedSeconds: task.elapsedSeconds,
        startedAt: startedAt,
        taskData: task.toMap(),
      );
      return;
    }
  }
}

/// A task id whose details are being fetched, so a second tap waits.
String? _openingTaskId;

/// Opens the same details sheet the tasks tab shows (start, edit, move,
/// report, delete) for a capsule of today's chart. The home only knows a
/// task's progress, so the whole task is fetched first.
Future<void> _openTaskDetails(
    BuildContext context, DashboardTaskItem item) async {
  if (_openingTaskId != null) return;
  _openingTaskId = item.id;
  final cubit = context.read<DashboardCubit>();
  final api = GraphQLTasksApi(context.read<GraphQLRepository>());
  final today = Jalali.now();

  Map<String, dynamic>? task;
  try {
    final tasks = await api.fetchSchedule(start: today, end: today.addDays(1));
    task = tasks.where((t) => t['id'] == item.id).firstOrNull;
  } catch (error) {
    debugPrint('Dashboard task details failed: $error');
  } finally {
    _openingTaskId = null;
  }
  if (!context.mounted) return;
  if (task == null) {
    showReToast(context, 'دریافت تسک ناموفق بود. دوباره امتحان کن.',
        ReToastType.failed);
    return;
  }
  final details = task;

  final action =
      await showTaskDetailsSheet(context, task: details, timed: true);
  if (!context.mounted || action == null) return;

  switch (action) {
    case TaskSheetAction.primary:
      await context.to<void>(StudyDeskScreen(task: details, onPop: () {}));
    case TaskSheetAction.edit:
      final edited = await context.to<Map<String, dynamic>>(
        AddTimedTaskScreen(task: details),
      );
      if (edited == null || !context.mounted) return;
      showReToast(context, 'تسک با موفقیت ویرایش شد', ReToastType.success);
    case TaskSheetAction.report:
      // The sheet offers a report only once a timed task is done.
      final saved = await showTaskReportPopup(
        context,
        initial: details['report'] as TaskReport?,
        onSubmit: (report) => api.saveReport(details, report),
      );
      if (saved != null && context.mounted) {
        showReToast(context, 'گزارش تسک ثبت شد', ReToastType.success);
      }
    case TaskSheetAction.move:
      final day = await showMoveTaskSheet(context, task: details, today: today);
      if (day == null || !context.mounted) return;
      try {
        await api.moveTask(details, day);
        if (context.mounted) {
          showReToast(context, 'تسک منتقل شد', ReToastType.success);
        }
      } catch (error) {
        if (!context.mounted) return;
        showReToast(
          context,
          error is TaskActionException
              ? error.message
              : 'جابه‌جایی تسک ناموفق بود. دوباره امتحان کن.',
          ReToastType.failed,
        );
      }
    case TaskSheetAction.delete:
      await requestDeleteTask(context, details);
  }
  if (context.mounted) unawaited(cubit.load());
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.state});

  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DashboardCubit>();
    final tasks = state.tasks;

    return Column(
      children: [
        Container(
          color: AppColors.white,
          child: const SafeArea(
            child: Column(
              children: [
                AppTabHeader('خوش اومدی'),
                // A message from the team, until the inbox is opened.
                HomeAnnouncementRow(),
                // Under the title, so the offer stays in view without
                // pushing the page down.
                InstallAppCard(),
                SizedBox(height: 16),
              ],
            ),
          ),
        ),
        Expanded(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Where you stand today, joined to the header: who you
                  // are, today's study and the multiplier.
                  _DashboardSection(
                    failed: state.hasFailed(DashboardSection.profile),
                    ready: state.profile != null,
                    skeleton: const _SkeletonUserInfo(),
                    onRetry: cubit.retry,
                    builder: () => _ProfileCard(state: state),
                  ),
                  // Then the one thing the home is for: start studying.
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: FreeStudyCard(
                      todayTasks: tasks,
                      onBack: cubit.load,
                    ),
                  ),
                  // A new student's first steps, above everything else
                  // until they are done.
                  ListenableBuilder(
                    listenable: OnboardingStore.instance,
                    builder: (context, _) {
                      final onboarding = OnboardingStore.instance;
                      if (!onboarding.showChecklist) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 24),
                        child: StartChecklistCard(
                          store: onboarding,
                          onPlan: () => TasksScreen.openToday(context),
                          onStudy: () => TasksScreen.openToday(context),
                          onGoal: () => openGoals(context),
                        ),
                      );
                    },
                  ),
                  // Today's plan: the second way to start, a planned task.
                  const SizedBox(height: 28),
                  _DashboardSection(
                    failed: state.hasFailed(DashboardSection.tasks),
                    ready: tasks != null,
                    skeleton: const _SkeletonActivity(),
                    onRetry: cubit.retry,
                    // Rebuilt by the app's live timer: a task started,
                    // paused or finished anywhere shows here at once, and a
                    // running one fills second by second.
                    builder: () => ListenableBuilder(
                      listenable: TaskTimerService.instance,
                      builder: (context, _) => TodayActivityWidget(
                        date: JalaliText.fullDay(Jalali.now()),
                        tasks: liveTodayTasks(
                          tasks!,
                          TaskTimerService.instance,
                        ),
                        consistency: state.consistency,
                        onAllTasksTap: () => navigateToIndex(context, 1, 0),
                        onAddTap: () => context.to(
                          AddTimedTaskScreen(onBack: cubit.load),
                        ),
                        onOpenTask: (task) => context.to<void>(
                          StudyDeskScreen(task: task.toMap(), onPop: () {}),
                        ),
                        onTaskDetails: (task) =>
                            _openTaskDetails(context, task),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Today's Leitner review; hidden until the box has cards.
                  ListenableBuilder(
                    listenable: NotesStore.instance,
                    builder: (context, _) {
                      final box = NotesStore.instance.box;
                      if (!NotesStore.instance.loaded || box.total == 0)
                        return const SizedBox.shrink();
                      return const Padding(
                        padding: EdgeInsets.only(bottom: 24),
                        child: ReviewBoxCard(compact: true),
                      );
                    },
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The user, their plan, and the two numbers that keep them going: today's
/// study and the score multiplier.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.state});

  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final profile = state.profile;
    final consistency = state.consistency;
    final isPremium = profile?.isPremium ?? false;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(48)),
      ),
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.gray1,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Column(
          children: [
            Row(
              children: [
                UserAvatar(
                  imageUrl: profile?.avatarURL,
                  name: profile?.fullName,
                  size: 56,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ReText(
                        profile?.displayName ?? 'کاربر سایمو',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        maxLines: 1,
                      ),
                      const SizedBox(height: 7),
                      PlanBadge(
                        isPremium: isPremium,
                        onTap: isPremium
                            ? null
                            : () => openPremium(context, source: 'dashboard'),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'پروفایل',
                  child: GestureDetector(
                    onTap: () => navigateToIndex(context, 4, 0),
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.white,
                      ),
                      child: const Icon(IconsaxPlusLinear.setting_2),
                    ),
                  ),
                ),
              ],
            ),
            // The goal, seen every time the app opens.
            if (state.goals != null) ...[
              const SizedBox(height: 12),
              _GoalStrip(goals: state.goals!),
            ],
            if (state.goals == null) const SizedBox(height: 12),
            StudyMetricsRow(
              consistency: consistency,
              currentTab: 0,
            ),
          ],
        ),
      ),
    );
  }
}

/// The goals in the profile card, seen on every open: one pill per goal in
/// the metrics' style (flag, title, date, days left in large), swiped
/// sideways when there are several, the main goal first, dots below. No
/// goal yet: one pill that asks for it. Tap: the goals page.
class _GoalStrip extends StatefulWidget {
  const _GoalStrip({required this.goals});

  /// Already filtered to running goals and ordered by the cubit.
  final List<DashboardGoal> goals;

  @override
  State<_GoalStrip> createState() => _GoalStripState();
}

class _GoalStripState extends State<_GoalStrip> {
  final _pages = PageController();
  int _page = 0;

  @override
  void didUpdateWidget(_GoalStrip old) {
    super.didUpdateWidget(old);
    if (_page >= widget.goals.length && widget.goals.isNotEmpty) {
      _page = widget.goals.length - 1;
      _pages.jumpToPage(_page);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final goals = widget.goals;
    if (goals.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: _GoalPill(goal: null),
      );
    }
    // The dots sit inside the pill's bottom edge: sliding adds no height.
    return SizedBox(
      // The pill and room below it for its shadow.
      height: _GoalPill.height + 12,
      child: Stack(
        children: [
          PageView.builder(
            key: const ValueKey('home-goals'),
            controller: _pages,
            itemCount: goals.length,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Align(
                alignment: Alignment.topCenter,
                child: _GoalPill(goal: goals[i]),
              ),
            ),
          ),
          if (goals.length > 1)
            PositionedDirectional(
              start: 0,
              end: 0,
              top: _GoalPill.height - 9,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < goals.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        width: i == _page ? 10 : 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: i == _page ? _GoalPill.color : AppColors.gray2,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GoalPill extends StatelessWidget {
  const _GoalPill({required this.goal});

  /// Null: no goal yet.
  final DashboardGoal? goal;

  static const double height = 62;

  static const Color color = AppColors.success;

  @override
  Widget build(BuildContext context) {
    final goal = this.goal;
    final target = goal?.targetDate?.toLocal();
    int? days;
    if (target != null) {
      final now = DateTime.now();
      days = DateTime(target.year, target.month, target.day)
          .difference(DateTime(now.year, now.month, now.day))
          .inDays;
    }
    final String sub;
    if (goal == null) {
      sub = 'بنویسش تا هر روز ببینیش';
    } else if (target == null) {
      sub = 'بدون موعد';
    } else if (days! < 0) {
      sub = 'موعدش گذشته';
    } else {
      final date = Jalali.fromDateTime(target);
      sub = 'تا ${JalaliText.dayMonth(date)} ${date.year}';
    }

    return Semantics(
      button: true,
      label: goal == null ? 'نوشتن هدف' : 'هدف: ${goal.title}',
      excludeSemantics: true,
      child: GestureDetector(
        key:
            ValueKey(goal == null ? 'home-goal-empty' : 'home-goal-${goal.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => openGoals(context, goalId: goal?.id),
        child: Container(
          height: height,
          padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 16, 0),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.12),
                blurRadius: 14,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(
                  goal == null ? Icons.flag_outlined : Icons.flag_rounded,
                  size: 19,
                  color: AppColors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ReText(
                      goal?.title ?? 'هدفت چیه؟',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                      maxLines: 1,
                    ),
                    const SizedBox(height: 2),
                    ReText(
                      sub,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: days != null && days < 0
                          ? AppColors.errorColor
                          : AppColors.gray,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (goal == null)
                // The metrics' trailing circle, with a plus.
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.gray2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add_rounded,
                      size: 16, color: AppColors.black1),
                )
              else if (days != null && days >= 0)
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ReText(
                      days == 0 ? 'امروز' : convertToPersianNumbers('$days'),
                      fontSize: days == 0 ? 15 : 22,
                      fontWeight: FontWeight.w900,
                      color: AppColors.black1,
                      lineHeight: 1.1,
                    ),
                    if (days > 0)
                      const ReText(
                        'روز مونده',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.gray,
                      ),
                  ],
                )
              else
                const Icon(Icons.chevron_left_rounded,
                    color: AppColors.gray, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// One part of the home screen: its content once there is data for it, its
/// own skeleton until then, or a retry row if loading it failed. Data already
/// on screen stays while it refreshes, so a return to the screen shows no
/// skeleton at all.
class _DashboardSection extends StatelessWidget {
  const _DashboardSection({
    required this.ready,
    required this.failed,
    required this.skeleton,
    required this.onRetry,
    required this.builder,
  });

  final bool ready;
  final bool failed;
  final Widget skeleton;
  final VoidCallback onRetry;
  final Widget Function() builder;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (ready) {
      child = KeyedSubtree(key: const ValueKey('ready'), child: builder());
    } else if (failed) {
      child = _SectionRetry(key: const ValueKey('failed'), onRetry: onRetry);
    } else {
      child = _Shimmer(key: const ValueKey('loading'), child: skeleton);
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, if (current != null) current],
      ),
      child: child,
    );
  }
}

/// Shown in place of a section that could not load and has nothing cached.
class _SectionRetry extends StatelessWidget {
  const _SectionRetry({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onRetry,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 56,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: AppColors.gray2),
        ),
        child: const Row(
          textDirection: TextDirection.rtl,
          children: [
            Expanded(
              child: ReText(
                'دریافت اطلاعات ناموفق بود',
                textAlign: TextAlign.right,
                color: AppColors.gray,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(width: 12),
            ReText(
              'تلاش دوباره',
              color: AppColors.black1,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
            SizedBox(width: 6),
            Icon(Icons.refresh_rounded, size: 18, color: AppColors.black1),
          ],
        ),
      ),
    );
  }
}

class _Shimmer extends StatelessWidget {
  const _Shimmer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) {
        return const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFE4E5E8), Color(0xFFF7F7F8), Color(0xFFE4E5E8)],
          stops: [0.25, 0.5, 0.75],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}

class _SkeletonUserInfo extends StatelessWidget {
  const _SkeletonUserInfo();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(48),
      ),
      child: const Column(
        children: [
          Row(
            children: [
              _SkeletonBox(width: 56, height: 56, radius: 100),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SkeletonBox(width: 110, height: 15, radius: 8),
                    SizedBox(height: 10),
                    _SkeletonBox(width: 90, height: 25, radius: 20),
                  ],
                ),
              ),
              SizedBox(width: 14),
              _SkeletonBox(width: 56, height: 56, radius: 100),
            ],
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _SkeletonBox(height: 62, radius: 30)),
              SizedBox(width: 10),
              Expanded(child: _SkeletonBox(height: 62, radius: 30)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SkeletonActivity extends StatelessWidget {
  const _SkeletonActivity();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 32),
          child: Row(
            children: [
              _SkeletonBox(width: 120, height: 18, radius: 8),
              Spacer(),
              _SkeletonBox(width: 90, height: 36, radius: 100),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32),
          ),
          child: Column(
            children: [
              const _SkeletonBox(height: 52, radius: 100),
              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  7,
                  (index) => const _SkeletonBox(
                    width: 38,
                    height: 93,
                    radius: 100,
                  ),
                ),
              ),
              const SizedBox(height: 80),
            ],
          ),
        ),
      ],
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  const _SkeletonBox({
    this.width = double.infinity,
    required this.height,
    required this.radius,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
