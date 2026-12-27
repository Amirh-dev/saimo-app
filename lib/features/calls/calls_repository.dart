import 'package:simo_learn/data/graphql/graphql_repository.dart';

import 'voice_call.dart';

/// The call's fields, shared with the live inbox subscription.
const String kCallFields =
    'id status recorded ringsUntil answeredAt counselor { id fullName avatarURL }';

class CallsRepository {
  CallsRepository(this._graphql);

  final GraphQLRepository _graphql;

  /// The call this student is in or being rung for, if any.
  Future<VoiceCall?> active() async {
    final data = await _graphql.rawRequest(query: 'query ActiveCall { activeCall { $kCallFields } }');
    final call = data['activeCall'];
    return call is Map<String, dynamic> ? VoiceCall.fromJson(call) : null;
  }

  /// Answers a ringing call, or comes back to one that is on.
  Future<CallSession> join(String callID) async {
    final data = await _graphql.rawRequest(
      query: 'mutation JoinCall(\$callID: UUID!) '
          '{ joinCall(callID: \$callID) { url token call { $kCallFields } } }',
      variables: {'callID': callID},
    );
    final session = data['joinCall'] as Map<String, dynamic>;
    return CallSession(
      call: VoiceCall.fromJson(session['call'] as Map<String, dynamic>),
      url: session['url'].toString(),
      token: session['token'].toString(),
    );
  }

  /// Refuses a ringing call, or hangs up.
  Future<void> end(String callID) async {
    await _graphql.rawRequest(
      query: r'mutation EndCall($callID: UUID!) { endCall(callID: $callID) { id } }',
      variables: {'callID': callID},
    );
  }
}
