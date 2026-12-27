import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/data/notifications/call_notification.dart';

void main() {
  test('knows the pushes about calls from the rest', () {
    expect(isCallPush({'type': 'INCOMING_CALL'}), isTrue);
    expect(isCallPush({'type': 'CALL_STOPPED_RINGING'}), isTrue);
    expect(isCallPush({'type': 'NEW_MESSAGE'}), isFalse);
    expect(isCallPush({}), isFalse);
  });
}
