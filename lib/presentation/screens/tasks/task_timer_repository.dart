import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/data/notifications/task_reminder_service.dart';

import 'package:simo_learn/graphql/mutations/__generated__/start_timed_task.req.gql.dart';
import 'package:simo_learn/graphql/mutations/__generated__/pause_timed_task.req.gql.dart';
import 'package:simo_learn/graphql/mutations/__generated__/complete_timed_task.req.gql.dart';

class TaskTimerRepository {
  final GraphQLRepository graphQLRepository;

  TaskTimerRepository(this.graphQLRepository);

  Future<dynamic> startTimedTask(String id) async {
    final response = await graphQLRepository.requestOnce(
      GStartTimedTaskReq(
        (b) => b..vars.id = id,
      ),
    );

    if (response.hasErrors) {
      throw Exception(
        response.graphqlErrors?.first.message ?? "Start timer failed",
      );
    }

    final task = response.data?.startTimedTask;
    if (task != null) {
      AppAnalytics.instance.timerStarted(
        plannedMinutes: task.durationM,
        resumed: task.elapsedSeconds > 0,
      );
    }
    return task;
  }

  Future<dynamic> pauseTimedTask(String id) async {
    final response = await graphQLRepository.requestOnce(
      GPauseTimedTaskReq(
        (b) => b..vars.id = id,
      ),
    );

    if (response.hasErrors) {
      throw Exception(
        response.graphqlErrors?.first.message ?? "Pause timer failed",
      );
    }

    final task = response.data?.pauseTimedTask;
    if (task != null) {
      AppAnalytics.instance.timerPaused(
        elapsedMinutes: task.elapsedSeconds ~/ 60,
        plannedMinutes: task.durationM,
      );
    }
    return task;
  }

  Future<dynamic> completeTimedTask(String id) async {
    final response = await graphQLRepository.requestOnce(
      GCompleteTimedTaskReq(
        (b) => b..vars.id = id,
      ),
    );

    if (response.hasErrors) {
      throw Exception(
        response.graphqlErrors?.first.message ?? "Complete timer failed",
      );
    }

    await TaskReminderService.instance.cancel(id);

    final task = response.data?.completeTimedTask;
    if (task != null) {
      AppAnalytics.instance.taskCompleted(
        timed: true,
        via: 'timer',
        plannedMinutes: task.durationM,
        studiedMinutes: task.elapsedSeconds ~/ 60,
      );
    }
    return task;
  }
}
