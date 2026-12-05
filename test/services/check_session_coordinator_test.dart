import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/check_session_coordinator.dart';

void main() {
  test('session token 只接受本进程前缀', () {
    final token = CheckSessionCoordinator.tokenFor(42);
    expect(CheckSessionCoordinator.sessionFromToken(token), 42);
    expect(CheckSessionCoordinator.sessionFromToken('other:42'), isNull);
    expect(CheckSessionCoordinator.sessionFromToken(null), isNull);
  });
}
