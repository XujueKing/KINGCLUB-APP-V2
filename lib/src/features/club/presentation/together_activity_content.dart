import 'package:flutter/material.dart';

import '../../../core/media/cached_media_image.dart';
import '../data/together_activity_invite.dart';
import '../data/together_play.dart';
import 'legacy_club_components.dart';
import 'together_seat_cards.dart';

String togetherActivityDateLabel(DateTime date) {
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '星期${weekdays[date.weekday - 1]} ${date.month}月${date.day}日';
}

class TogetherStatusBarShade extends StatelessWidget {
  const TogetherStatusBarShade({super.key});

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: inset == 0 ? 0 : inset + 18,
      child: const IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xdd000000),
                Color(0xaa000000),
                Colors.transparent,
              ],
              stops: [0, .5, 1],
            ),
          ),
        ),
      ),
    );
  }
}

class TogetherActivityRoster extends StatefulWidget {
  const TogetherActivityRoster({
    super.key,
    required this.date,
    required this.length,
    required this.avatar,
    this.onInvite,
    this.emptyLabel = '暂无报名成员',
  });

  final String date, emptyLabel;
  final int length;
  final Widget Function(int index, double size) avatar;
  final VoidCallback? onInvite;

  @override
  State<TogetherActivityRoster> createState() => _TogetherActivityRosterState();
}

class _TogetherActivityRosterState extends State<TogetherActivityRoster> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    const columns = 8;
    const spacing = 6.0;
    final total = widget.length;
    final invite = widget.onInvite;
    final limit = columns * 4 - (invite == null ? 0 : 1);
    final visible = _expanded || total < limit ? total : limit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.date, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        if (visible == 0 && invite == null)
          Text(widget.emptyLabel, style: const TextStyle(color: Colors.white60))
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final size =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return GridView.builder(
                padding: EdgeInsets.zero,
                primary: false,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: spacing,
                  mainAxisSpacing: 12,
                ),
                itemCount: visible + (invite == null ? 0 : 1),
                itemBuilder: (context, index) => index < visible
                    ? widget.avatar(index, size)
                    : Semantics(
                        label: '邀请新成员',
                        button: true,
                        child: InkWell(
                          onTap: invite,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.all(color: legacyGold),
                            ),
                            child: const Icon(
                              Icons.add_circle_outline,
                              color: legacyGold,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
              );
            },
          ),
        if (total > limit) ...[
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
            label: Text(_expanded ? '收起成员' : '更多成员（${total - limit}）'),
          ),
        ],
      ],
    );
  }
}

class FridayRoster extends StatelessWidget {
  const FridayRoster({super.key, required this.party});
  final TogetherParty party;

  @override
  Widget build(BuildContext context) {
    // A partial public roster cannot identify which positions are vacant.
    if (party.participantCount > party.participants.length) {
      return TogetherPublicRoster(party: party);
    }
    final slots = {
      for (final (i, member) in party.participants.indexed)
        member.seatIndex ?? i: member,
    };
    return TogetherActivityRoster(
      key: ValueKey(party.ref),
      date: togetherActivityDateLabel(party.startsAt),
      length: party.capacity,
      avatar: (index, size) {
        final member = slots[index];
        if (member != null) {
          return TogetherMemberAvatar(
            member: member,
            size: size,
            borderRadius: BorderRadius.zero,
            onTap: member.account != null
                ? null
                : () => showModalBottomSheet<void>(
                    context: context,
                    backgroundColor: const Color(0xff2b2826),
                    builder: (_) => SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('成员资料'),
                            const SizedBox(height: 20),
                            TogetherMemberAvatar(member: member, size: 88),
                            const SizedBox(height: 12),
                            Text(
                              member.name,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 6),
                            Text('${party.theme} · 已预定'),
                          ],
                        ),
                      ),
                    ),
                  ),
          );
        }
        if (party.seatGenders.isEmpty) {
          return TogetherMemberAvatar(
            size: size,
            borderRadius: BorderRadius.zero,
          );
        }
        final boy = party.seatGenders[index] == TogetherGender.male;
        return ColoredBox(
          color: boy ? const Color(0xff262e41) : const Color(0xff3d2836),
          child: Center(
            child: Image.asset(
              boy
                  ? 'assets/legacy/friendship/man3.png'
                  : 'assets/legacy/friendship/woman3.png',
              height: size * .52,
              semanticLabel: boy ? '男生空位' : '女生空位',
            ),
          ),
        );
      },
    );
  }
}

class TogetherPublicRoster extends StatelessWidget {
  const TogetherPublicRoster({super.key, required this.party, this.onInvite});

  final TogetherParty party;
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) => TogetherActivityRoster(
    date: togetherActivityDateLabel(party.startsAt),
    length: party.participants.length,
    onInvite: onInvite,
    emptyLabel: party.participantCount == 0 ? '暂无报名成员' : '报名成员暂未展示',
    avatar: (index, size) => TogetherMemberAvatar(
      member: party.participants[index],
      size: size,
      borderRadius: BorderRadius.zero,
    ),
  );
}

class TogetherActivityInviteCard extends StatelessWidget {
  const TogetherActivityInviteCard({
    super.key,
    required this.invitation,
    this.showAction = false,
    this.loadingArtwork = false,
  });

  final TogetherActivityInvite invitation;
  final bool showAction;
  final bool loadingArtwork;

  @override
  Widget build(BuildContext context) => Container(
    width: 228,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF352E29),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 22,
              child: switch (invitation.storeLogo) {
                null => const Icon(
                  Icons.storefront,
                  size: 20,
                  color: legacyGold,
                ),
                final logo when logo.startsWith('assets/') => Image.asset(logo),
                final logo => CachedMediaImage(logo, fit: BoxFit.contain),
              },
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                invitation.store.isEmpty ? '活动邀请' : invitation.store,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: legacyGold, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          invitation.title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (invitation.artwork != null || loadingArtwork) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: AspectRatio(
              aspectRatio: 5 / 4,
              child: switch (invitation.artwork) {
                null => const ColoredBox(color: Color(0xFF393229)),
                final artwork when artwork.startsWith('assets/') => Image.asset(
                  artwork,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
                final artwork => CachedMediaImage(
                  artwork,
                  alignment: Alignment.topCenter,
                  placeholder: const ColoredBox(color: Color(0xFF393229)),
                ),
              },
            ),
          ),
        ],
        const SizedBox(height: 5),
        TogetherInvitationMetadata(
          schedule: invitation.schedule,
          address: '',
          style: const TextStyle(color: Colors.white70),
        ),
        if (showAction) ...[
          const Divider(color: Colors.white24),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('查看活动', style: TextStyle(color: legacyGold)),
              Icon(Icons.chevron_right, color: legacyGold, size: 18),
            ],
          ),
        ],
      ],
    ),
  );
}

class TogetherInvitationMetadata extends StatelessWidget {
  const TogetherInvitationMetadata({
    super.key,
    required this.schedule,
    required this.address,
    required this.style,
  });

  final String schedule, address;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (schedule.isNotEmpty)
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(schedule, maxLines: 1, style: style),
        ),
      if (address.isNotEmpty)
        Text(
          address,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
    ],
  );
}

class TogetherActivitySection extends StatelessWidget {
  const TogetherActivitySection({
    super.key,
    required this.title,
    required this.content,
  });

  final String title, content;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 12),
      Text(
        content,
        style: const TextStyle(
          color: Colors.white60,
          fontSize: 15,
          height: 1.8,
        ),
      ),
    ],
  );
}
