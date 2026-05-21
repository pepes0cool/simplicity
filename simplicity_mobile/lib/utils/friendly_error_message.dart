import 'package:simplicity_mobile/services/api_service.dart';

String friendlyErrorMessage(Object error, {required String fallback}) {
  if (error is ApiException) {
    if (error.statusCode == 401) {
      return 'Your session has expired. Please sign in again.';
    }
    if (error.statusCode >= 500) {
      return 'Something went wrong on our side. Please try again later.';
    }

    final message = error.message.trim();
    if (message.isNotEmpty && !_looksTechnical(message)) {
      return message;
    }
  }
  return fallback;
}

bool _looksTechnical(String message) {
  final lower = message.toLowerCase();
  return lower.contains('exception') ||
      lower.contains('internal server error') ||
      lower.contains('xmlhttprequest') ||
      lower.contains('socketexception') ||
      lower.contains('clientexception') ||
      lower.contains('failed host lookup');
}
