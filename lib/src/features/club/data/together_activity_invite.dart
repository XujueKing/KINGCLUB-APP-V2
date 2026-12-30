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
  static const _publicBase = 'https://api.wuyexin.cn/kingclub-v2/activity/v1/';
  static const _appBase = 'kingclub://activity/v1/';
  String get publicLink => '$_publicBase$ref';
  String get link => '$_appBase$ref';
  static final _reference = RegExp(
    '^(?:${RegExp.escape(_appBase)}|${RegExp.escape(_publicBase)})'
    r'([A-Za-z0-9_-]{1,64})$',
  );

  String message({String note = ''}) => [
    'KINGCLUB 活动邀请',
    title,
    schedule,
    store,
    link,
    if (note.trim().isNotEmpty) note.trim(),
  ].join('\n');

  static TogetherActivityInvite? fromMessage(String message) {
    if (!message.contains('activity/v1/')) return null;
    final lines = message.trim().replaceAll('\r\n', '\n').split('\n');
    if (lines.length == 1) {
      final link = _reference.firstMatch(lines.single);
      return link == null
          ? null
          : TogetherActivityInvite(
              ref: link[1]!,
              title: 'KINGCLUB 活动邀请',
              schedule: '',
              store: '',
            );
    }
    // The system share sheet omits the chat heading and ends with the public URL.
    if (lines.length >= 5 && lines.first == 'KINGCLUB 活动邀请') {
      lines.removeAt(0);
    } else if (lines.length != 4 || !lines.last.startsWith(_publicBase)) {
      return null;
    }
    if (lines[0].isEmpty || lines[1].isEmpty) return null;
    final match = _reference.firstMatch(lines[3]);
    if (match == null) return null;
    return TogetherActivityInvite(
      ref: match[1]!,
      title: lines[0],
      schedule: lines[1],
      store: lines[2],
      note: lines.skip(4).join('\n'),
    );
  }
}
