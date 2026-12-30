import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/session/secure_session_store.dart';

const fridayInvitationReviewEnabled = bool.fromEnvironment(
  'KINGCLUB_AA_INVITATION_REVIEW',
);
const fridayInvitationReviewTitle = '99元周五卡颜派对';

DateTime fridayInvitationReviewDate(int week) =>
    DateTime.utc(2026, 12, 4 + 7 * week);

DateTime fridayInvitationReviewRelease(int week) {
  final date = fridayInvitationReviewDate(week);
  return DateTime.utc(date.year, date.month, date.day - 1, 4);
}

String fridayInvitationReviewLabel(int week) {
  final date = fridayInvitationReviewDate(week);
  return '星期五 ${date.month}月${date.day}日';
}

class FridayInvitationReviewBookings {
  FridayInvitationReviewBookings._(this._account);

  static Future<FridayInvitationReviewBookings?> forMember() async {
    final session = await SecureSessionStore().readSession();
    final account = (session?['account'] as Map?)?['userAccount'];
    return account is String && account.isNotEmpty
        ? FridayInvitationReviewBookings._(account)
        : null;
  }

  final String _account;
  static const _storage = FlutterSecureStorage();
  String get _key => 'kingclub.together.friday-review.next.$_account';

  // The first session is prebooked in the review build so both states can be reviewed.
  Future<List<int>> read() async => [
    0,
    if (await _storage.read(key: _key) == 'confirmed') 1,
  ];

  Future<void> registerNextWeek() =>
      _storage.write(key: _key, value: 'confirmed');
}
