import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/design_system/king_components.dart';
import '../data/friday_invitation_review_bookings.dart';

bool showFridayInvitationReview(String title) =>
    fridayInvitationReviewEnabled &&
    title.contains('周五') &&
    title.contains('卡颜');

const _panel = Color(0xFF262225);
const _gold = Color(0xFFD5B89A);
const _previewNames = [
  '阿辰',
  '小白',
  '山川',
  '小满',
  '豆包',
  '阿梨',
  '顾北',
  '柚子',
  '可乐',
  '阿眠',
  '言午',
  '小岛',
  '橘子',
  '晴川',
  '长风',
  '阿鹿',
  '周周',
  '可颂',
  '阿南',
  '桃桃',
  '北屿',
  '小七',
  '十六',
  '栗子',
  '云野',
  '团子',
  '白舟',
  '星星',
  '大橙',
  '小雨',
  '清越',
  '米粒',
  '阿泽',
  '许愿',
  '云开',
  '阿雾',
  '可川',
  '一一',
];
const _avatarSlots = [
  0,
  13,
  12,
  3,
  4,
  5,
  6,
  29,
  8,
  9,
  25,
  11,
  2,
  1,
  27,
  15,
  10,
  17,
  18,
  23,
  20,
  21,
  22,
  19,
  24,
  28,
  26,
  14,
  16,
  7,
  30,
  31,
  0,
  1,
  2,
  3,
  6,
  5,
];

const _nextPreviewNames = [
  '远山',
  '小禾',
  '明川',
  '晴子',
  '阿洛',
  '海盐',
  '南泽',
  '知秋',
  '石头',
  '米苏',
  '星野',
  '小雯',
  '橙光',
  '亦然',
  '舟舟',
  '苏苏',
  '木白',
  '荔枝',
  '阿森',
  '小月',
  '江野',
  '雨桐',
  '小川',
  '青栀',
  '向阳',
  '燕子',
  '子墨',
  '小音',
  '一诺',
  '白露',
  '锦程',
  '糖豆',
  '闻舟',
  '云舒',
  '阿牧',
  '暮雪',
  '北辰',
  '山茶',
];

int _reviewAvatarSlot(int week, int member) =>
    week == 0 ? _avatarSlots[member] : (member ~/ 2) % 16 + 16 * (member % 2);

class TogetherInvitationReview extends StatefulWidget {
  const TogetherInvitationReview({
    super.key,
    required this.title,
    this.week = 0,
    this.registered = false,
    this.registrantAvatar,
  });

  final String title;
  final int week;
  final bool registered;
  final ImageProvider? registrantAvatar;

  @override
  State<TogetherInvitationReview> createState() =>
      _TogetherInvitationReviewState();
}

class _TogetherInvitationReviewState extends State<TogetherInvitationReview> {
  bool _expanded = false;
  List<String> get _names =>
      widget.week == 0 ? _previewNames : _nextPreviewNames;
  // The first session's sample total already includes the viewer.
  int get _registeredCount =>
      _names.length + (widget.week == 0 ? 0 : (widget.registered ? 1 : 0));

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white12),
    ),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '活动报名',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Text(
                '$_registeredCount 人已报名',
                style: const TextStyle(color: _gold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '周四集中随机配桌 · 每桌 5 男 5 女\n周五 12:00 在我的订单公布个人卡座',
            style: TextStyle(color: Colors.white70, height: 1.5),
          ),
          const SizedBox(height: 16),
          _roster(),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
            label: Text(_expanded ? '收起成员' : '更多成员（${_registeredCount - 31}）'),
          ),
        ],
      ),
    ),
  );

  Widget _roster() {
    final count =
        (_expanded ? _registeredCount : 31) - (widget.registered ? 1 : 0);
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 6.0;
        final size = (constraints.maxWidth - spacing * 7) / 8;
        return Wrap(
          spacing: spacing,
          runSpacing: 12,
          children: [
            if (widget.registered)
              Semantics(
                container: true,
                image: true,
                label: '我的报名头像',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: SizedBox.square(
                    dimension: size,
                    child: widget.registrantAvatar == null
                        ? const ColoredBox(
                            color: Color(0xFF3C3438),
                            child: Icon(Icons.person_outline, color: _gold),
                          )
                        : Image(
                            image: widget.registrantAvatar!,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                          ),
                  ),
                ),
              ),
            for (var index = 0; index < count; index++)
              Semantics(
                container: true,
                image: true,
                label: _names[index],
                child: _ReviewAvatar(
                  slot: _reviewAvatarSlot(widget.week, index),
                  size: size,
                  nextWeek: widget.week != 0,
                ),
              ),
            Semantics(
              container: true,
              button: true,
              label: '邀请新成员',
              child: InkWell(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => _ReviewInvitationDialog(
                    title: widget.title,
                    week: widget.week,
                  ),
                ),
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    border: Border.all(color: _gold),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Icon(
                    Icons.add_circle_outline,
                    color: _gold,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ReviewAvatar extends StatelessWidget {
  const _ReviewAvatar({
    required this.slot,
    required this.size,
    this.nextWeek = false,
  });

  final int slot;
  final double size;
  final bool nextWeek;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(7),
    child: SizedBox.square(
      dimension: size,
      child: OverflowBox(
        alignment: Alignment(2 * (slot % 8) / 7 - 1, 2 * (slot ~/ 8) / 3 - 1),
        minWidth: size * 8,
        maxWidth: size * 8,
        minHeight: size * 4,
        maxHeight: size * 4,
        child: Image.asset(
          nextWeek
              ? 'assets/club/registration-avatars-next.webp'
              : 'assets/club/registration-avatars.webp',
          fit: BoxFit.fill,
          excludeFromSemantics: true,
        ),
      ),
    ),
  );
}

class FridayInvitationReviewOrderPage extends StatefulWidget {
  const FridayInvitationReviewOrderPage({
    super.key,
    required this.week,
    this.clock = DateTime.now,
  });

  final int week;
  final DateTime Function() clock;

  @override
  State<FridayInvitationReviewOrderPage> createState() =>
      _FridayInvitationReviewOrderPageState();
}

class _FridayInvitationReviewOrderPageState
    extends State<FridayInvitationReviewOrderPage> {
  Timer? _releaseTimer;
  bool get _released =>
      !widget.clock().isBefore(fridayInvitationReviewRelease(widget.week));

  @override
  void initState() {
    super.initState();
    if (!_released) {
      _releaseTimer = Timer(
        fridayInvitationReviewRelease(widget.week).difference(widget.clock()),
        () => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _releaseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF101010),
    appBar: kingAppBar(
      context: context,
      title: const Text('活动订单'),
      backgroundColor: const Color(0xFF101010),
      leading: KingBackButton(onPressed: () => Navigator.of(context).pop()),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            fridayInvitationReviewTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            '${fridayInvitationReviewLabel(widget.week)} · 已报名 · 审核样例',
            style: const TextStyle(color: _gold),
          ),
          const SizedBox(height: 24),
          if (_released)
            _ReviewMyTable(week: widget.week)
          else
            const Text(
              '周五 12:00 公布你的卡座、同桌头像和入场二维码。',
              style: TextStyle(color: Colors.white70),
            ),
        ],
      ),
    ),
  );
}

class _ReviewMyTable extends StatelessWidget {
  const _ReviewMyTable({required this.week});

  final int week;

  @override
  Widget build(BuildContext context) {
    final random = Random(fridayInvitationReviewDate(week).day);
    final men = week == 0
        ? [0, 3, 6, 12, 16, 19, 25]
        : List.generate(16, (index) => index);
    final women = week == 0
        ? [1, 4, 7, 8, 14, 23, 28, 30]
        : List.generate(16, (index) => index + 16);
    men.shuffle(random);
    women.shuffle(random);
    return Column(
      children: [
        Text('我的卡座', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text(
          'V02',
          style: TextStyle(
            color: _gold,
            fontSize: 36,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF302A2D),
            borderRadius: BorderRadius.circular(12),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = ((constraints.maxWidth - 54) / 5).clamp(0.0, 52.0);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (label, icon, slots) in [
                    ('第一排男生', 'man3', men.take(5)),
                    ('第二排女生', 'woman3', women.take(5)),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Semantics(
                        label: label,
                        child: Row(
                          children: [
                            Image.asset(
                              'assets/legacy/friendship/$icon.png',
                              width: 18,
                              height: 22,
                            ),
                            for (final slot in slots)
                              Padding(
                                padding: const EdgeInsets.only(left: 7),
                                child: _ReviewAvatar(
                                  slot: slot,
                                  size: size,
                                  nextWeek: week != 0,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        QrImageView(
          data:
              'KINGCLUB-DEMO:${fridayInvitationReviewDate(week).toIso8601String().split('T').first}:V02:MEMBER-01',
          size: 168,
          backgroundColor: Colors.white,
        ),
        const SizedBox(height: 10),
        const Text('入场二维码 · 审核样例', style: TextStyle(color: Colors.white70)),
      ],
    );
  }
}

enum _InviteChannel {
  club('CLUB 联系人', ['陆嘉', '南乔', '许安'], [3, 8, 14]),
  wechat('微信', ['林舟', '小夏', '知远'], [9, 4, 21]);

  const _InviteChannel(this.label, this.members, this.avatars);
  final String label;
  final List<String> members;
  final List<int> avatars;
}

class _ReviewInvitationDialog extends StatefulWidget {
  const _ReviewInvitationDialog({required this.title, required this.week});

  final String title;
  final int week;

  @override
  State<_ReviewInvitationDialog> createState() =>
      _ReviewInvitationDialogState();
}

class _ReviewInvitationDialogState extends State<_ReviewInvitationDialog> {
  _InviteChannel? _channel;
  int? _selected;
  bool _receipt = false;

  @override
  Widget build(BuildContext context) {
    final channel = _channel;
    void close() => Navigator.of(context).pop();
    return AlertDialog(
      backgroundColor: _panel,
      scrollable: true,
      title: Text(
        _receipt
            ? '活动邀请'
            : channel == null
            ? '邀请新成员'
            : '选择${channel.label}',
      ),
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (channel == null)
              for (final choice in _InviteChannel.values)
                ListTile(
                  title: Text(choice.label),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() => _channel = choice),
                )
            else if (_receipt) ...[
              Text('收件人预览 · ${channel.members[_selected!]}'),
              const SizedBox(height: 12),
              Card(
                color: const Color(0xFF352D2E),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${fridayInvitationReviewLabel(widget.week)} · 20:00',
                      ),
                      const Text('KINGCLUB 湖南工大店'),
                      const SizedBox(height: 8),
                      if (channel == _InviteChannel.club)
                        FilledButton(
                          onPressed: close,
                          child: const Text('查看活动'),
                        )
                      else
                        Wrap(
                          spacing: 6,
                          children: [
                            FilledButton(
                              onPressed: close,
                              child: const Text('打开小程序'),
                            ),
                            OutlinedButton(
                              onPressed: close,
                              child: const Text('打开 App'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ] else
              for (var index = 0; index < channel.members.length; index++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _ReviewAvatar(
                    slot: channel.avatars[index],
                    size: 36,
                  ),
                  title: Text(channel.members[index]),
                  selected: _selected == index,
                  trailing: Icon(
                    _selected == index
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                  ),
                  onTap: () => setState(() => _selected = index),
                ),
          ],
        ),
      ),
      actions: [
        if (channel != null && !_receipt) ...[
          TextButton(
            onPressed: () => setState(() {
              _channel = null;
              _selected = null;
            }),
            child: const Text('返回'),
          ),
          FilledButton(
            onPressed: _selected == null
                ? null
                : () => setState(() => _receipt = true),
            child: const Text('发送邀请 · 预览'),
          ),
        ] else
          TextButton(onPressed: close, child: Text(_receipt ? '关闭预览' : '取消')),
      ],
    );
  }
}
