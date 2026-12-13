import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../../core/design_system/king_components.dart';
import '../../../core/design_system/king_notice.dart';
import '../../../core/media/cached_media_image.dart';
import '../../../core/session/secure_session_store.dart';
import '../../contacts/data/contact_name_index.dart';
import '../../contacts/data/contacts_controller.dart';
import '../../messaging/data/chat_outbox.dart';
import '../../messaging/data/messaging_repository.dart';
import '../../messaging/presentation/chat_member_avatar.dart';
import '../../messaging/presentation/direct_chat_page.dart';
import '../data/together_activity_invite.dart';
import '../data/together_play.dart';
import 'together_activity_content.dart';
import 'together_activity_feedback_page.dart';

const _gold = Color(0xFFD5B89A);
const _clubLogo = 'assets/legacy/aa/kingclub-store.png';

typedef _ActivityContact = ({String name, String account});
typedef _InvitationAvatar = Widget Function(
  _ActivityContact contact,
  double size,
);

Future<void> showLiveActivityInvitation(
  BuildContext context,
  TogetherParty party,
) async {
  final invitation = TogetherActivityInvite.fromParty(party);
  final poster = invitation.artwork;
  final artwork = poster == null
      ? Image.asset(_clubLogo, fit: BoxFit.cover)
      : poster.startsWith('assets/')
      ? Image.asset(poster, fit: BoxFit.cover, alignment: Alignment.topCenter)
      : CachedMediaImage(
          poster,
          alignment: Alignment.topCenter,
          errorBuilder: (_, _, _) => Image.asset(_clubLogo),
        );
  final channel = await _chooseInvitationChannel(
    context,
    card: _ShareActivityCard(
      title: invitation.title,
      schedule: invitation.schedule,
      store: invitation.store,
      artwork: artwork,
    ),
  );
  if (!context.mounted || channel == null) return;
  final activityText = [
    invitation.title,
    invitation.schedule,
    invitation.store,
    party.scheduleOnly ? party.place : invitation.publicLink,
  ].where((line) => line.isNotEmpty).join('\n');
  switch (channel) {
    case _InviteChannel.club:
      await _sendClubInvitation(
        context,
        invitation,
        scheduleText: party.scheduleOnly ? activityText : null,
      );
      return;
    case _InviteChannel.copyLink:
      if (party.scheduleOnly) {
        KingNotice.of(context).show('本场尚未生成活动链接');
        return;
      }
      await Clipboard.setData(ClipboardData(text: invitation.link));
      if (context.mounted) {
        KingNotice.of(context).show('活动链接已复制，可发到 Kingclub 聊天');
      }
      return;
    case _InviteChannel.feedback:
      return;
    case _InviteChannel.wechat:
    case _InviteChannel.moments:
    case _InviteChannel.more:
      break;
  }
  await _shareText(context, activityText);
}

Future<void> _shareText(BuildContext context, String activityText) async {
  try {
    final opened = await const MethodChannel('kingclub/activity-share')
        .invokeMethod<bool>('shareText', activityText);
    if (opened == true) return;
  } on PlatformException {
    // A platform share failure leaves the activity open.
  } on MissingPluginException {
    // The system share sheet is implemented on Android and iOS.
  }
  if (context.mounted) KingNotice.of(context).show('当前设备无法打开系统分享');
}

Future<void> _sendClubInvitation(
  BuildContext context,
  TogetherActivityInvite invitation, {
  String? scheduleText,
}) async {
  final MessagingRepository repository;
  try {
    repository = await MessagingRepository.open();
  } catch (_) {
    if (context.mounted) KingNotice.of(context).show('请重新登录后邀请好友');
    return;
  }
  if (!context.mounted) return;
  final contacts = ContactsController(repository);
  final profiles = <String, Future<Map<String, dynamic>>>{};
  Widget avatar(_ActivityContact contact, double size) {
    final account = contact.account;
    return ChatMemberAvatar(
      account: account,
      profile: profiles.putIfAbsent(
        account,
        () => repository.avatarProfile(account),
      ),
      size: size,
    );
  }

  final outbox = SecureChatOutbox(repository.account);
  try {
    unawaited(contacts.refresh());
    final recipients = await Navigator.of(context).push<List<_ActivityContact>>(
      MaterialPageRoute(
        builder: (_) =>
            _ActivityContactPicker(contacts: contacts, avatar: avatar),
      ),
    );
    if (recipients == null || !context.mounted) return;
    final sent = await _showShareSheet<List<_ActivityContact>>(
      context,
      title: '发送活动邀请',
      content: (_) => _ActivityInvitationConfirmation(
        recipients: recipients,
        invitation: invitation,
        contacts: contacts,
        avatar: avatar,
        send: (recipients, note) async {
          final session = await SecureSessionStore().readSession();
          if ((session?['account'] as Map?)?['userAccount'] !=
              repository.account) {
            throw StateError('登录状态已变化');
          }
          final text = scheduleText == null
              ? invitation.message(note: note)
              : [
                  scheduleText,
                  if (note.trim().isNotEmpty) note.trim(),
                ].join('\n');
          final now = DateTime.now().toUtc().toIso8601String();
          await outbox.putAll([
            for (final recipient in recipients)
              {
                'clientMessageId': const Uuid().v4(),
                'recipient': recipient.account,
                'sender': repository.account,
                'text': text,
                'createdDate': now,
                'status': 'queued',
              },
          ]);
        },
      ),
    );
    if (!context.mounted || sent == null) return;
    final first = sent.first;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DirectChatPage(
          peerName: first.name,
          peerAccount: first.account,
          repository: repository,
          chatOutbox: outbox,
        ),
      ),
    );
  } finally {
    contacts.dispose();
  }
}

Future<_InviteChannel?> _chooseInvitationChannel(
  BuildContext context, {
  required _ShareActivityCard card,
}) => _showShareSheet<_InviteChannel>(
  context,
  title: '分享至',
  content: (sheetContext) {
    Widget row(List<_InviteChannel> options) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final option in options)
          Expanded(
            child: _ShareOption(
              option: option,
              onTap: () {
                final navigator = Navigator.of(sheetContext);
                if (option == _InviteChannel.feedback) {
                  navigator.push<void>(
                    MaterialPageRoute(
                      builder: (_) => const TogetherActivityFeedbackPage(),
                    ),
                  );
                  return;
                }
                navigator.pop(option);
              },
            ),
          ),
      ],
    );
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          card,
          const SizedBox(height: 10),
          row(const [
            _InviteChannel.club,
            _InviteChannel.wechat,
            _InviteChannel.moments,
          ]),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, thickness: 1, color: _shareDivider),
          ),
          row(const [
            _InviteChannel.copyLink,
            _InviteChannel.feedback,
            _InviteChannel.more,
          ]),
        ],
      ),
    );
  },
);

enum _InviteChannel {
  club('Kingclub好友'),
  wechat('微信好友'),
  moments('朋友圈'),
  copyLink('复制链接'),
  feedback('意见反馈'),
  more('更多');

  const _InviteChannel(this.label);

  final String label;
}

class _ShareOption extends StatelessWidget {
  const _ShareOption({required this.option, required this.onTap});

  final _InviteChannel option;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (background, symbol, isTool) = switch (option) {
      _InviteChannel.club => (
        Colors.black,
        Image.asset(_clubLogo, fit: BoxFit.cover),
        false,
      ),
      _InviteChannel.wechat => (
        const Color(0xFF00C924),
        ClipOval(
          child: Transform.scale(
            scale: 1.02,
            child: Image.asset(
              'assets/club/share-wechat.png',
              fit: BoxFit.cover,
            ),
          ),
        ),
        false,
      ),
      _InviteChannel.moments => (
        Colors.white,
        Padding(
          padding: const EdgeInsets.all(6),
          child: Image.asset(
            'assets/club/share-moments.png',
            fit: BoxFit.contain,
          ),
        ),
        false,
      ),
      _InviteChannel.copyLink => (
        _shareToolSurface,
        const Icon(Icons.link_rounded),
        true,
      ),
      _InviteChannel.feedback => (
        _shareToolSurface,
        const Icon(Icons.edit_note_rounded),
        true,
      ),
      _InviteChannel.more => (
        _shareToolSurface,
        const Icon(Icons.more_horiz_rounded),
        true,
      ),
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: isTool ? 36 : 46,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(isTool ? 8 : 10),
                child: ColoredBox(
                  color: background,
                  child: ExcludeSemantics(
                    child: IconTheme(
                      data: const IconThemeData(color: _shareAccent, size: 19),
                      child: Center(child: symbol),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              option.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isTool ? _shareMuted : _shareInk,
                fontSize: isTool ? 12 : 13,
                height: 1.35,
                fontWeight: isTool ? FontWeight.w500 : FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _shareSurface = Color(0xFF2B2826);
const _shareInk = Color(0xFFF4EEE6);
const _shareMuted = Color(0xFFC5BCB0);
const _shareAccent = Color(0xFFE2C5A4);
const _shareToolSurface = Color(0xFF393430);
const _shareDivider = Color(0xFF4D443E);

class _ShareActivityCard extends StatelessWidget {
  const _ShareActivityCard({
    required this.title,
    required this.schedule,
    required this.store,
    required this.artwork,
  });

  final String title;
  final String schedule;
  final String store;
  final Widget artwork;

  @override
  Widget build(BuildContext context) {
    const metadata = TextStyle(
      color: _shareMuted,
      fontSize: 12,
      height: 1.4,
      letterSpacing: 0,
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF37322E),
        border: Border.all(color: const Color(0xFF4A423B)),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(width: 46, height: 46, child: artwork),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _shareInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(height: 3),
                TogetherInvitationMetadata(
                  schedule: schedule,
                  address: store,
                  style: metadata,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityInvitationConfirmation extends StatefulWidget {
  const _ActivityInvitationConfirmation({
    required this.recipients,
    required this.invitation,
    required this.contacts,
    required this.avatar,
    required this.send,
  });

  final List<_ActivityContact> recipients;
  final TogetherActivityInvite invitation;
  final ContactsController contacts;
  final _InvitationAvatar avatar;
  final Future<void> Function(List<_ActivityContact>, String) send;

  @override
  State<_ActivityInvitationConfirmation> createState() =>
      _ActivityInvitationConfirmationState();
}

class _ActivityInvitationConfirmationState
    extends State<_ActivityInvitationConfirmation> {
  late List<_ActivityContact> _recipients = widget.recipients;
  final _note = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _editRecipients() async {
    FocusScope.of(context).unfocus();
    final recipients = await Navigator.of(context).push<List<_ActivityContact>>(
      MaterialPageRoute(
        builder: (_) => _ActivityContactPicker(
          initialSelection: _recipients,
          contacts: widget.contacts,
          avatar: widget.avatar,
        ),
      ),
    );
    if (recipients != null && mounted) setState(() => _recipients = recipients);
  }

  Future<void> _send() async {
    final note = _note.text.trim();
    setState(() => _sending = true);
    try {
      await widget.send(_recipients, note);
    } catch (_) {
      if (mounted) {
        setState(() => _sending = false);
        KingNotice.of(context).show('邀请发送失败，请重试');
      }
      return;
    }
    if (mounted) Navigator.pop(context, _recipients);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('发送给：', style: TextStyle(color: _shareMuted)),
          const SizedBox(height: 16),
          Semantics(
            button: true,
            label: '修改收件人',
            child: InkWell(
              onTap: _sending ? null : _editRecipients,
              borderRadius: BorderRadius.circular(8),
              child: Row(
                children: [
                  for (final recipient in _recipients.take(3))
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: widget.avatar(recipient, 42),
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _recipients.map((person) => person.name).join('、'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _shareInk, fontSize: 17),
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: _shareMuted, size: 19),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: TogetherActivityInviteCard(invitation: widget.invitation),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            enabled: !_sending,
            maxLength: 300,
            style: const TextStyle(color: _shareInk),
            decoration: InputDecoration(
              hintText: '留言（选填）',
              hintStyle: const TextStyle(color: _shareMuted),
              counterText: '',
              filled: true,
              fillColor: _shareToolSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _sending ? null : () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _shareAccent,
                    foregroundColor: const Color(0xFF201813),
                  ),
                  onPressed: _sending ? null : _send,
                  child: Text(_sending ? '发送中…' : '发送'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Future<T?> _showShareSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder content,
}) => showModalBottomSheet<T>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  backgroundColor: _shareSurface,
  barrierColor: const Color(0xA80E0B0B),
  showDragHandle: false,
  shape: const RoundedRectangleBorder(
    side: BorderSide(color: Color(0xFF49423D)),
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  clipBehavior: Clip.antiAlias,
  builder: (sheetContext) => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(20, 11, 20, 21),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const SizedBox(width: 46),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _shareInk,
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                  height: 1.35,
                  letterSpacing: 0,
                ),
              ),
            ),
            IconButton(
              tooltip: '关闭',
              onPressed: () => Navigator.pop(sheetContext),
              constraints: const BoxConstraints.tightFor(width: 46, height: 46),
              padding: EdgeInsets.zero,
              icon: const Icon(
                Icons.close_rounded,
                color: _shareMuted,
                size: 22,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Flexible(child: content(sheetContext)),
      ],
    ),
  ),
);

class _ActivityContactPicker extends StatefulWidget {
  const _ActivityContactPicker({
    this.initialSelection = const [],
    required this.contacts,
    required this.avatar,
  });

  final List<_ActivityContact> initialSelection;
  final ContactsController contacts;
  final _InvitationAvatar avatar;

  @override
  State<_ActivityContactPicker> createState() => _ActivityContactPickerState();
}

class _ActivityContactPickerState extends State<_ActivityContactPicker> {
  late final _selected = widget.initialSelection.toSet();
  final _sectionKeys = <String, GlobalKey>{};
  String _query = '';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.contacts,
    builder: (context, _) => _buildPicker(context),
  );

  Widget _buildPicker(BuildContext context) {
    final liveContacts = widget.contacts;
    final available = liveContacts
        .search(_query)
        .map(
          (contact) => (name: contact.displayName, account: contact.account),
        );
    final contacts =
        available
            .map(
              (contact) => (
                contact: contact,
                phonetic: contactPhoneticKey(contact.name),
              ),
            )
            .toList()
          ..sort((a, b) => a.phonetic.compareTo(b.phonetic));
    final sections = <String, List<_ActivityContact>>{};
    for (final entry in contacts) {
      final section = contactIndexSection(entry.phonetic);
      (sections[section] ??= []).add(entry.contact);
    }

    const background = Color(0xFF151515);
    const listSurface = Color(0xFF1E1E1E);
    const muted = Color(0xFFABA49C);
    return Scaffold(
      backgroundColor: background,
      appBar: kingAppBar(context: context, title: const Text('选择联系人')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: '搜索',
                prefixIcon: const Icon(Icons.search_rounded, color: muted),
                filled: true,
                fillColor: listSurface,
                border: OutlineInputBorder(
                  borderSide: BorderSide.none,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          Expanded(
            child: ColoredBox(
              color: listSurface,
              child: sections.isEmpty && liveContacts.error != null
                  ? Center(
                      child: TextButton(
                        onPressed: () => liveContacts.refresh(),
                        child: const Text('通讯录读取失败，点击重试'),
                      ),
                    )
                  : sections.isEmpty && liveContacts.hasSnapshot == false
                  ? const Center(child: CircularProgressIndicator())
                  : sections.isEmpty
                  ? const Center(
                      child: Text('没有找到联系人', style: TextStyle(color: muted)),
                    )
                  : Stack(
                      alignment: Alignment.centerRight,
                      children: [
                        Positioned.fill(
                          child: SingleChildScrollView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(0, 4, 34, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final section in sections.entries) ...[
                                  Padding(
                                    key: _sectionKeys.putIfAbsent(
                                      section.key,
                                      GlobalKey.new,
                                    ),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      9,
                                      0,
                                      4,
                                    ),
                                    child: Text(
                                      section.key,
                                      style: const TextStyle(color: muted),
                                    ),
                                  ),
                                  for (final contact in section.value)
                                    InkWell(
                                      onTap: () => setState(() {
                                        if (!_selected.remove(contact)) {
                                          _selected.add(contact);
                                        }
                                      }),
                                      child: Semantics(
                                        checked: _selected.contains(contact),
                                        child: Row(
                                          children: [
                                            const SizedBox(width: 15),
                                            Icon(
                                              _selected.contains(contact)
                                                  ? Icons.check_circle_rounded
                                                  : Icons
                                                        .radio_button_unchecked,
                                              color: _selected.contains(contact)
                                                  ? _gold
                                                  : muted,
                                              size: 23,
                                            ),
                                            const SizedBox(width: 15),
                                            widget.avatar(contact, 40),
                                            const SizedBox(width: 13),
                                            Expanded(
                                              child: Container(
                                                alignment: Alignment.centerLeft,
                                                constraints:
                                                    const BoxConstraints(
                                                      minHeight: 56,
                                                    ),
                                                decoration: const BoxDecoration(
                                                  border: Border(
                                                    bottom: BorderSide(
                                                      color: Color(0xFF33302E),
                                                    ),
                                                  ),
                                                ),
                                                child: Text(
                                                  contact.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Color(0xFFF3EFEA),
                                                    fontSize: 16,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (_query.trim().isEmpty)
                          SafeArea(
                            top: false,
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (final section in sections.keys)
                                      InkWell(
                                        onTap: () {
                                          final target = _sectionKeys[section]
                                              ?.currentContext;
                                          if (target != null) {
                                            Scrollable.ensureVisible(
                                              target,
                                              duration: const Duration(
                                                milliseconds: 180,
                                              ),
                                            );
                                          }
                                        },
                                        child: SizedBox(
                                          width: 30,
                                          height: 22,
                                          child: Center(
                                            child: Text(
                                              section,
                                              style: const TextStyle(
                                                color: muted,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _selected.isEmpty ? '选择好友' : '已选 ${_selected.length} 人',
                    style: const TextStyle(color: muted),
                  ),
                ),
                FilledButton(
                  onPressed: _selected.isEmpty
                      ? null
                      : () => Navigator.pop(context, _selected.toList()),
                  style: FilledButton.styleFrom(
                    backgroundColor: _gold,
                    foregroundColor: _shareInk,
                    minimumSize: const Size(78, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('完成'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
