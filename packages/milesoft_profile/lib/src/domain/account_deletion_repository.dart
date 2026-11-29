import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/src/domain/profile_repository.dart';

enum DeletionStatus { pending, complete }

/// A secret capability. Keep it in memory and out of URLs and diagnostics.
final class DeletionReceipt {
  DeletionReceipt(this.value) {
    if (value.isEmpty) throw const FormatException('Invalid deletion receipt.');
  }

  final String value;
}

abstract interface class AccountDeletionRepository {
  Future<Result<DeletionReceipt>> request(ProfileSessionScope scope);
  Future<Result<DeletionStatus>> status(DeletionReceipt receipt);
}
