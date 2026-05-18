import 'package:simplicity_mobile/services/api_service.dart';

String friendlyErrorMessage(Object error, {required String fallback}) {
  if (error is ApiException && error.message.trim().isNotEmpty) {
    return error.message;
  }
  return fallback;
}
