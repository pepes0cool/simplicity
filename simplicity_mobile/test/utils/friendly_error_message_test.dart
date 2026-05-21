import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';

void main() {
  test('maps expired sessions to a sign-in message', () {
    final message = friendlyErrorMessage(
      const ApiException(401, 'Session expired.'),
      fallback: 'Unable to load data. Please try again.',
    );

    expect(message, 'Your session has expired. Please sign in again.');
  });

  test('maps raw server errors to a friendly retry message', () {
    final message = friendlyErrorMessage(
      const ApiException(500, 'Internal Server Error'),
      fallback: 'Unable to load data. Please try again.',
    );

    expect(
      message,
      'Something went wrong on our side. Please try again later.',
    );
  });

  test('keeps specific API messages that are already friendly', () {
    final message = friendlyErrorMessage(
      const ApiException(400, 'Enter a valid email address.'),
      fallback: 'Unable to continue. Please try again.',
    );

    expect(message, 'Enter a valid email address.');
  });
}
