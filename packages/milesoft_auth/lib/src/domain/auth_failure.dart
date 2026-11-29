import 'package:milesoft_core/milesoft_core.dart';

/// Safe reasons an adapter can attach to the existing core failure type.
enum AuthFailureReason {
  cancelled('cancelled', FailureCode.transient),
  invalidCredentials('invalid_credentials', FailureCode.authorization),
  network('network', FailureCode.transient),
  rateLimited('rate_limited', FailureCode.transient),
  recentLoginRequired('recent_login_required', FailureCode.authorization),
  providerUnavailable('provider_unavailable', FailureCode.transient),
  accountCollision('account_collision', FailureCode.authorization),
  operationInProgress('operation_in_progress', FailureCode.transient);

  const AuthFailureReason(this.code, this.category);

  static const _issueKey = 'auth';

  final String code;
  final FailureCode category;

  Failure toFailure() => Failure(
    category,
    fieldIssues: [ValidationIssue(fieldKey: _issueKey, code: code)],
  );

  static AuthFailureReason? fromFailure(Failure failure) {
    for (final reason in values) {
      if (reason.category == failure.code &&
          failure.fieldIssues.any(
            (issue) => issue.fieldKey == _issueKey && issue.code == reason.code,
          )) {
        return reason;
      }
    }
    return null;
  }
}
