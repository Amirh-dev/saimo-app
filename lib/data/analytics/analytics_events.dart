import 'package:simo_learn/data/analytics/app_analytics.dart';

/// Every event the app sends to Google Analytics, in one place.
///
/// Names follow Google's recommended events where one fits (`login`,
/// `sign_up`, `begin_checkout`, `purchase`, `tutorial_begin`), so their
/// standard reports fill in. The rest are Saimo's own. Parameters are codes
/// and numbers only; see [AppAnalytics] on privacy.
///
/// To see a custom parameter in reports, register it once in Google
/// Analytics: Admin, Custom definitions, Create custom dimension (for text)
/// or metric (for numbers), event scope, with the same name.
extension AnalyticsEvents on AppAnalytics {
  // ---------------------------------------------------------------- account

  /// A new account was created (registration finished).
  void signUp() => log('sign_up', {'method': 'phone'});

  /// An existing account signed in with a code.
  void login() => log('login', {'method': 'phone'});

  /// Who the student is, for splitting every report. Sent after sign-in and
  /// whenever the profile changes. Only the fields given are updated.
  void studentTraits({String? major, String? studyTime, bool? hasCounselor}) {
    if (major != null) setProperty('major', major);
    if (studyTime != null) setProperty('study_time', studyTime);
    if (hasCounselor != null) {
      setProperty('has_counselor', hasCounselor ? 'yes' : 'no');
    }
  }

  // ------------------------------------------------------------ onboarding

  /// A new account entered the first-steps guide.
  void onboardingBegan() => log('tutorial_begin');

  /// One first step done: `welcome`, `planned`, `studied`, `goal_set` or
  /// `offer_shown`. Each is sent once per account, so the steps make a funnel.
  void onboardingStep(String step) => log('onboarding_step', {'step': step});

  // ----------------------------------------------------------------- tasks

  /// [source]: `form` (the full page), `quick_add` (the sheet).
  void taskCreated({
    required bool timed,
    required String source,
    required int weekdays,
    required bool reminder,
    int? plannedMinutes,
    int tagCount = 0,
    bool hasGoal = false,
  }) =>
      log('task_created', {
        'task_type': timed ? 'timed' : 'checklist',
        'source': source,
        'repeat': weekdays > 0 ? 'weekly' : 'once',
        'weekdays': weekdays > 0 ? weekdays : null,
        'has_reminder': reminder,
        'planned_min': plannedMinutes,
        'tag_count': tagCount,
        'has_goal': hasGoal,
      });

  void taskEdited({required bool timed}) =>
      log('task_edited', {'task_type': timed ? 'timed' : 'checklist'});

  void taskMoved() => log('task_moved');

  /// [scope]: which occurrences of a weekly task, or `single`.
  void taskDeleted({required String scope}) =>
      log('task_deleted', {'scope': scope});

  /// A task was finished. [via]: `timer` (the study desk) or `check` (ticked
  /// off in a list). [studiedMinutes] is the timer's real time.
  void taskCompleted({
    required bool timed,
    required String via,
    int? plannedMinutes,
    int? studiedMinutes,
  }) =>
      log('task_completed', {
        'task_type': timed ? 'timed' : 'checklist',
        'via': via,
        'planned_min': plannedMinutes,
        'studied_min': studiedMinutes,
        'finished_plan': plannedMinutes != null &&
                plannedMinutes > 0 &&
                studiedMinutes != null
            ? studiedMinutes >= plannedMinutes
            : null,
      });

  /// A done task was put back to do.
  void taskReopened() => log('task_reopened');

  /// The after-task self report was saved.
  void taskReportSaved() => log('task_report_saved');

  // ----------------------------------------------------------------- timer

  /// [resumed]: the task already had time on it.
  void timerStarted({int? plannedMinutes, required bool resumed}) =>
      log('timer_started', {'planned_min': plannedMinutes, 'resumed': resumed});

  void timerPaused({int? elapsedMinutes, int? plannedMinutes}) =>
      log('timer_paused', {
        'elapsed_min': elapsedMinutes,
        'planned_min': plannedMinutes,
      });

  // ----------------------------------------------------------------- goals

  void goalCreated({bool hasDeadline = false}) =>
      log('goal_created', {'has_deadline': hasDeadline});

  void goalEdited() => log('goal_edited');

  /// [status]: the goal's new status code, such as `COMPLETED`.
  void goalStatusChanged(String status) =>
      log('goal_status_changed', {'status': status});

  void goalDeleted() => log('goal_deleted');

  // ------------------------------------------------------------ counseling

  void counselorListViewed() =>
      log('view_item_list', {'item_list_id': 'counselors'});

  /// A counselor's details page was opened. [counselorId] is their profile
  /// id, not a name.
  void counselorViewed(String counselorId) => log('view_item', {
        'item_id': counselorId,
        'item_category': 'counselor',
      });

  /// The plan sheet was opened for a counselor.
  void plansViewed(String counselorId) =>
      log('counseling_plans_viewed', {'counselor_id': counselorId});

  /// A discount code was checked; [status] is the server's verdict code.
  void discountChecked(String status) =>
      log('discount_checked', {'status': status});

  /// The student pressed pay and a gateway was requested. Amounts are toman;
  /// Google Analytics gets them as rial (IRR), its currency for Iran.
  void checkoutBegan({
    required String counselorId,
    required String plan,
    required int months,
    required bool discount,
    int? amountToman,
  }) =>
      log('begin_checkout', {
        'counselor_id': counselorId,
        'plan': plan,
        'months': months,
        'has_discount': discount,
        'amount_toman': amountToman,
        if (amountToman != null) 'value': amountToman * 10,
        if (amountToman != null) 'currency': 'IRR',
      });

  /// How a payment ended, when it did not succeed: `failed`, `cancelled`,
  /// `pending` or `unknown`; `error` when the gateway never opened.
  void checkoutEnded(String outcome) =>
      log('checkout_result', {'outcome': outcome});

  /// A counseling purchase was paid and is active.
  void purchased({
    required String transactionId,
    String? plan,
    int? months,
    int? amountToman,
  }) =>
      log('purchase', {
        'transaction_id': transactionId,
        'item_category': 'counseling',
        'plan': plan,
        'months': months,
        'amount_toman': amountToman,
        if (amountToman != null) 'value': amountToman * 10,
        if (amountToman != null) 'currency': 'IRR',
      });

  // --------------------------------------------------------------- premium

  /// The premium page opened. [source]: `profile`, `dashboard`, `wardrobe`,
  /// `report`, `push`, `cards`; [active] whether the student already has premium.
  void premiumViewed({required String source, required bool active}) =>
      log('premium_viewed', {'source': source, 'active': active});

  /// A premium-only feature showed its lock: `skin`, `wardrobe` (premium
  /// hair, hats…), `report` or `cards`
  /// (the free flashcards of a kind are used up).
  void premiumGateShown(String feature) =>
      log('premium_gate', {'feature': feature});

  /// The student pressed pay for a premium plan. Amounts are toman; Google
  /// Analytics gets them as rial (IRR).
  void premiumCheckoutBegan({
    required int months,
    required int amountToman,
    required bool renewal,
  }) =>
      log('begin_checkout', {
        'item_category': 'premium',
        'months': months,
        'renewal': renewal,
        'amount_toman': amountToman,
        'value': amountToman * 10,
        'currency': 'IRR',
      });

  /// A premium payment that did not succeed: `failed`, `pending` or
  /// `error` (the gateway never opened).
  void premiumCheckoutEnded(String outcome) =>
      log('checkout_result', {'item_category': 'premium', 'outcome': outcome});

  /// A premium purchase was paid and premium is on.
  void premiumPurchased({
    required String transactionId,
    required int months,
    required int amountToman,
    required bool renewal,
  }) =>
      log('purchase', {
        'transaction_id': transactionId,
        'item_category': 'premium',
        'months': months,
        'renewal': renewal,
        'amount_toman': amountToman,
        'value': amountToman * 10,
        'currency': 'IRR',
      });

  /// The weekly report PDF was made and handed to the share sheet (or
  /// downloaded on the web).
  void weeklyReportShared() => log('weekly_report_shared');

  // ------------------------------------------------------------------ chat

  void messageSent() => log('message_sent');

  // ----------------------------------------------------------------- notes

  void noteOpened(String noteId) =>
      log('note_opened', {'note_id': noteId});

  /// A note's test was handed in. [kind]: the run kind code (pretest, final
  /// test, exam set).
  void noteTestSubmitted({
    required String noteId,
    required String kind,
    required int correct,
    required int wrong,
    required int skipped,
    required int seconds,
  }) {
    final answered = correct + wrong;
    log('note_test_submitted', {
      'note_id': noteId,
      'kind': kind,
      'correct': correct,
      'wrong': wrong,
      'skipped': skipped,
      'duration_s': seconds,
      'score_pct': answered + skipped > 0
          ? (100 * correct / (answered + skipped)).round()
          : null,
    });
  }

  void notePretestSkipped(String noteId) =>
      log('note_pretest_skipped', {'note_id': noteId});

  void notePracticeAnswered({required String noteId, required bool correct}) =>
      log('note_practice_answered', {'note_id': noteId, 'correct': correct});

  void noteSectionRead(String noteId) =>
      log('note_section_read', {'note_id': noteId});

  /// A card or question went into (or out of) the Leitner box.
  void reviewItemToggled({required String source, required bool added}) =>
      log(added ? 'review_item_added' : 'review_item_removed',
          {'source': source});

  /// A bought deck's cards were planned, [perDay] new ones a day.
  void noteCardsStarted(String noteId, {required int perDay}) =>
      log('note_cards_started', {'note_id': noteId, 'per_day': perDay});

  /// One Leitner card was rated; [level] is its new compartment (1 to 5).
  void reviewRated({required int rating, required int level}) =>
      log('review_rated', {'rating': rating, 'level': level});

  void noteQuestionReported(String reason) =>
      log('note_question_reported', {'reason': reason});

  void notePurchaseStarted(String noteId, {required int priceToman}) =>
      log('note_purchase_started', {
        'note_id': noteId,
        'amount_toman': priceToman,
        'free': priceToman == 0,
      });

  /// A note became the student's. A paid one is also a Google Analytics
  /// `purchase`, so revenue reports include notes next to counseling.
  void notePurchased(String noteId, {required int priceToman}) {
    log('note_purchased', {
      'note_id': noteId,
      'amount_toman': priceToman,
      'free': priceToman == 0,
    });
    if (priceToman > 0) {
      log('purchase', {
        'item_category': 'note',
        'item_id': noteId,
        'amount_toman': priceToman,
        'value': priceToman * 10,
        'currency': 'IRR',
      });
    }
  }

  // ------------------------------------------------------------ study hall

  void hallAvatarSaved() => log('hall_avatar_saved');

  void hallBuildingMoved() => log('hall_building_moved');

  void aquariumFishPicked(String kind) =>
      log('aquarium_fish_picked', {'fish': kind});

  // ------------------------------------------------- messages from the team

  /// [via]: how it was opened (`push`, `home`, `inbox`).
  void announcementOpened(String via) =>
      log('announcement_opened', {'via': via});

  void announcementClicked() => log('announcement_clicked');

  // ---------------------------------------------------------- notifications

  /// A push or reminder was tapped. [type] and [kind] are the push's codes,
  /// [destination] the page it opened.
  void notificationOpened({
    String? type,
    String? kind,
    required String destination,
  }) =>
      log('notification_opened', {
        'push_type': type,
        'push_kind': kind,
        'destination': destination,
      });

  /// The task alarm page was answered: `start`, `snooze` or `dismiss`.
  void alarmAnswered(String action) => log('alarm_action', {'action': action});

  /// A home-screen widget was tapped: `task` or `add`.
  void widgetOpened(String target) =>
      log('widget_opened', {'target': target});

  // ------------------------------------------------------------------ other

  /// [kind]: `complaint` or `suggestion`. The text itself is never sent.
  void feedbackSent({required String kind, required bool aboutCounselor}) =>
      log('feedback_sent', {'kind': kind, 'about_counselor': aboutCounselor});
}
