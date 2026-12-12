import 'together_play.dart';

/// A readable text message for older clients, with a stable activity reference.
class TogetherActivityInvite {
  const TogetherActivityInvite({
    required this.ref,
    required this.title,
    required this.schedule,
    required this.store,
    this.note = '',
    this.artwork,
    this.storeLogo,
  });

  factory TogetherActivityInvite.fromParty(TogetherParty party) {
    final start = party.startsAt;
    final end = party.endsAt;
    String date(DateTime time) => '${time.month}月${time.day}日';
    String clock(DateTime time) =>
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    final days = DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
    final endDate = switch (days) {
      0 => '',
      1 => '次日',
      _ => '${date(end)} ',
    };
    final store = party.storeName.trim().replaceFirst(
      RegExp(r'^KING\s*CLUB\s+', caseSensitive: false),
      'KINGCLUB',
    );
    return TogetherActivityInvite(
      ref: party.ref,
      title: party.theme.trim().replaceAll(RegExp(r'\s+'), ' '),
      schedule: '${date(start)} ${clock(start)}–$endDate${clock(end)}',
      store: (store.isEmpty ? party.place.trim() : store).replaceAll(
        RegExp(r'\s+'),
        ' ',
      ),
      storeLogo: party.storeLogo,
      artwork: party.detailPosters.firstOrNull,
    );
  }

  final String ref, title, schedule, store, note;
  final String? artwork, storeLogo;
  String get publicLink =>
      'https://api.wuyexin.cn/kingclub-v2/activity/v1/$ref';

  static final _reference = RegExp(
    r'^kingclub://activity/v1/([A-Za-z0-9_-]{1,64})$',
  );

  String get link => 'kingclub://activity/v1/$ref';

  String message({String note = ''}) => [
    'KINGCLUB 活动邀请',
    title,
    schedule,
    store,
    link,
    if (note.trim().isNotEmpty) note.trim(),
  ].join('\n');

  static TogetherActivityInvite? fromMessage(String message) {
    if (!message.startsWith('KINGCLUB 活动邀请\n')) {
      final link = _reference.firstMatch(message);
      return link == null
          ? null
          : TogetherActivityInvite(
              ref: link[1]!,
              title: 'KINGCLUB 活动邀请',
              schedule: '',
              store: '',
            );
    }
    final lines = message.split('\n');
    if (lines.length < 5 || lines[1].isEmpty || lines[2].isEmpty) return null;
    final match = _reference.firstMatch(lines[4]);
    if (match == null) return null;
    return TogetherActivityInvite(
      ref: match[1]!,
      title: lines[1],
      schedule: lines[2],
      store: lines[3],
      note: lines.skip(5).join('\n'),
    );
  }
}
