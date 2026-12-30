import 'package:flutter/material.dart';

import '../../home/presentation/home_content_cards.dart' show homeLocale;
import '../../commerce/presentation/store_home_page.dart';
import '../../auth/data/auth_repository_provider.dart';

import '../../../core/design_system/king_back_gesture.dart';
import '../../../core/formatters/money.dart';
import '../data/friday_invitation_review_bookings.dart';
import '../data/together_play.dart';
import '../data/together_activity_invite.dart';
import '../../../core/media/cached_media_image.dart';

import 'legacy_club_components.dart';
import 'together_play_page.dart';
import 'together_removal_page.dart';
import 'together_activity_close.dart';
import 'together_activity_content.dart';
import 'together_activity_sharing.dart' as activity_sharing;
import 'together_booking_page.dart';
import 'together_invitation_review.dart';
import 'together_seat_cards.dart';
import 'together_seat_picker.dart';
import 'together_ticket_page.dart';
import '../data/secure_together_play_repository.dart';

import 'package:uuid/uuid.dart';

Future<void> openTogetherStore(
  BuildContext context, {
  required TogetherParty party,
  required TogetherPlayRepository repository,
  required Future<void> Function(TogetherParty) onJoin,
  required Future<void> Function(TogetherParty) onAdmission,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => StoreHomePage(
      storeRef: party.storeRef,
      initialBrandName: party.cardStoreName,
      initialBranchName: party.cardStoreSubtitle,
      onActivity:
          (storeContext, ref, {required join, required onViewed}) async {
            final next = await repository.detail(ref);
            if (!storeContext.mounted) return;
            if (join &&
                !next.hasEnded &&
                next.canAct &&
                !next.hasAdmissionTicket &&
                !next.bookingClosed &&
                !next.weeklyFriday) {
              await onJoin(next);
              return;
            }
            await openTogetherActivity(
              storeContext,
              party: next,
              repository: repository,
              onJoin: onJoin,
              onAdmission: onAdmission,
              onViewed: onViewed,
              fromStore: true,
              initialReadComplete: true,
            );
          },
    ),
  ),
);

String togetherActivityHeroTag(String ref) => 'together-activity-$ref';

// Match the home card's direct rectangle path and easing, without flying
// the destination page, its list, or its network-backed image widgets.
class TogetherActivityRectTween extends RectTween {
  TogetherActivityRectTween({super.begin, super.end});
  @override
  Rect? lerp(double t) => Rect.lerp(begin, end, Curves.ease.transform(t));
}

RectTween togetherActivityRectTween(Rect? begin, Rect? end) =>
    TogetherActivityRectTween(begin: begin, end: end);

Widget togetherActivityPlaceholder(
  BuildContext context,
  Size size,
  Widget child,
) => SizedBox.fromSize(
  size: size,
  child: Offstage(child: TickerMode(enabled: false, child: child)),
);

Future<void> openTogetherActivity(
  BuildContext context, {
  required TogetherParty party,
  required TogetherPlayRepository repository,
  required Future<void> Function(TogetherParty) onJoin,
  required Future<void> Function(TogetherParty) onAdmission,
  required VoidCallback onViewed,
  ValueChanged<TogetherParty>? onLoaded,
  List<TogetherParty> feed = const [],
  ImageProvider? viewerAvatar,
  bool fromStore = false,
  bool initialReadComplete = false,
}) async {
  final route = PageRouteBuilder<void>(
    barrierColor: Colors.transparent,
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 300),
    reverseTransitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 300),
    pageBuilder: (_, animation, _) => TogetherActivityPage(
      feed: feed,
      entranceAnimation: animation,
      party: party,
      repository: repository,
      onJoin: onJoin,
      onAdmission: onAdmission,
      onViewed: onViewed,
      onLoaded: onLoaded,
      viewerAvatar: viewerAvatar,
      fromStore: fromStore,
      initialReadComplete: initialReadComplete,
    ),
    transitionsBuilder: (_, _, _, child) => child,
  );
  await Navigator.of(context).push<void>(route);
  await route.completed;
}

Future<void> openInvitedTogetherActivity(
  BuildContext context,
  String ref, {
  bool showTicket = false,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => _InvitedActivityPage(ref: ref, showTicket: showTicket),
  ),
);

class _InvitedActivityPage extends StatefulWidget {
  const _InvitedActivityPage({required this.ref, required this.showTicket});

  final String ref;
  final bool showTicket;

  @override
  State<_InvitedActivityPage> createState() => _InvitedActivityPageState();
}

class _InvitedActivityPageState extends State<_InvitedActivityPage> {
  final repository = SecureTogetherPlayRepository.secure(kingclubApiBaseUrl);
  late final detail = widget.showTicket
      ? repository.admission(widget.ref)
      : repository.detail(widget.ref);

  @override
  Widget build(BuildContext context) => FutureBuilder<TogetherParty>(
    future: detail,
    builder: (context, snapshot) {
      final party = snapshot.data;
      if (party == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('活动详情')),
          body: Center(
            child: snapshot.hasError
                ? const Text('活动暂不可用，请返回后重试')
                : const CircularProgressIndicator(),
          ),
        );
      }
      if (widget.showTicket) {
        return TogetherTicketPage(
          party: party,
          removalRepository: repository,
          initialReadComplete: true,
          reload: repository.admission,
        );
      }
      return TogetherActivityPage(
        party: party,
        repository: repository,
        initialReadComplete: true,
        onViewed: () {},
        onJoin: (party) => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) =>
                TogetherBookingPage(party: party, repository: repository),
          ),
        ),
        onAdmission: (party) => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => TogetherTicketPage(
              party: party,
              removalRepository: repository,
              reload: repository.admission,
            ),
          ),
        ),
      );
    },
  );
}

class TogetherActivityPage extends StatefulWidget {
  const TogetherActivityPage({
    super.key,
    required this.party,
    required this.repository,
    required this.onJoin,
    required this.onAdmission,
    required this.onViewed,
    this.feed = const [],
    this.onLoaded,
    this.viewerAvatar,
    this.entranceAnimation,
    this.initialReadComplete = false,
    this.fromStore = false,
  });
  final TogetherParty party;
  final TogetherPlayRepository repository;
  final Future<void> Function(TogetherParty) onJoin, onAdmission;
  final VoidCallback onViewed;
  final List<TogetherParty> feed;
  final ValueChanged<TogetherParty>? onLoaded;
  final ImageProvider? viewerAvatar;
  final Animation<double>? entranceAnimation;
  final bool initialReadComplete;
  final bool fromStore;
  @override
  State<TogetherActivityPage> createState() => _TogetherActivityPageState();
}

class _TogetherActivityPageState extends State<TogetherActivityPage> {
  final _cardBodyKey = GlobalKey();
  final _scroll = ScrollController();
  final _weeks = ScrollController();
  final _loadedWeeks = <String, TogetherParty>{};
  late TogetherParty _party = widget.party;
  bool get _weekly => _party.weeklyFriday;
  bool get _invitationReview =>
      _weekly && showFridayInvitationReview(_party.theme);
  FridayInvitationReviewBookings? _reviewBookings;
  List<int> _reviewRegisteredWeeks = const [];
  int _reviewWeek = 0;
  double _reviewDrag = 0;

  bool _loading = true, _loaded = false, _acting = false, _marked = false;
  bool _started = false;
  Animation<double>? _routeAnimation;
  String? _error;
  @override
  void initState() {
    super.initState();
    if (_invitationReview) _loadReviewBookings();
  }

  Future<void> _loadReviewBookings() async {
    final bookings = await FridayInvitationReviewBookings.forMember();
    if (bookings == null) return;
    final weeks = await bookings.read();
    if (!mounted) return;
    setState(() {
      _reviewBookings = bookings;
      _reviewRegisteredWeeks = weeks;
    });
  }

  Future<void> _registerReview() async {
    final bookings = _reviewBookings;
    if (bookings == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('确认报名'),
        content: Text('${fridayInvitationReviewLabel(1)}\n审核版报名不会扣款。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('确认'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await bookings.registerNextWeek();
      if (mounted) setState(() => _reviewRegisteredWeeks = const [0, 1]);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('报名保存失败，请重试')));
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || _routeAnimation != null) return;
    _routeAnimation =
        widget.entranceAnimation ?? ModalRoute.of(context)?.animation;
    _routeAnimation?.addStatusListener(_transitionChanged);
    if (_routeAnimation == null || _routeAnimation!.isCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startLoad());
    }
  }

  void _transitionChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) _startLoad();
  }

  void _startLoad() {
    if (_started || !mounted) return;
    if (_routeAnimation != null && !_routeAnimation!.isCompleted) return;
    _started = true;
    if (widget.initialReadComplete) {
      setState(() {
        _loaded = true;
        _loading = false;
        _marked = true;
      });
      widget.onViewed();
      return;
    }
    _load();
  }

  @override
  void dispose() {
    _weeks.dispose();
    _scroll.dispose();
    _routeAnimation?.removeStatusListener(_transitionChanged);
    super.dispose();
  }

  Future<void> _load([String? target]) async {
    final ref = target ?? _party.ref;
    final switching = ref != _party.ref;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final value = await widget.repository.detail(ref);
      if (value.ref != ref ||
          switching &&
              (value.weeklyFriday != _weekly ||
                  value.storeRef != _party.storeRef)) {
        throw StateError('Activity mismatch');
      }
      if (!mounted) return;
      setState(() {
        _party = value;
        if (_weekly) _loadedWeeks[value.ref] = value;
        _loaded = true;
      });
      widget.onLoaded?.call(value);
      if (!_marked) {
        _marked = true;
        widget.onViewed();
      }
    } catch (_) {
      if (!mounted) return;
      if (switching) {
        if (_weekly && _weeks.hasClients) {
          _weeks.jumpTo(
            _party.ref == widget.party.ref
                ? 0
                : _weeks.position.maxScrollExtent,
          );
        }
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('切换失败，已保留原场次，请重试')));
      } else {
        setState(() {
          _loaded = false;
          _error = '暂时无法加载活动详情';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _ready =>
      _loaded &&
      !_loading &&
      !_acting &&
      !_party.hasEnded &&
      !_party.activityCancelled;

  bool get _canJoin =>
      _ready &&
      !_party.hasAdmissionTicket &&
      (_party.bookingStatus == 'paying' ||
          _party.canAct ||
          _party.scheduleOnly &&
              _party.bookingOpen &&
              _party.eligible != false);

  Future<void> _join() async {
    if (!_canJoin) return;
    setState(() => _acting = true);
    try {
      await widget.onJoin(_party);
      if (mounted) await _load();
    } catch (_) {
      if (mounted) setState(() => _error = '暂时无法打开购买页面，请重试');
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _requestSeatChange() async {
    final choice = await showTogetherSeatPicker(
      context,
      _party,
      changing: true,
    );
    if (choice == null || !mounted) return;
    final input = TextEditingController();
    String? reason;
    try {
      reason = await showDialog<String>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('填写调座原因'),
          content: TextField(
            controller: input,
            maxLength: 300,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(hintText: '说明希望调整的原因，审批前保留原座位'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                if (input.text.trim().isNotEmpty) {
                  Navigator.pop(dialog, input.text.trim());
                }
              },
              child: const Text('提交申请'),
            ),
          ],
        ),
      );
    } finally {
      input.dispose();
    }
    if (reason == null || !mounted) return;
    setState(() => _acting = true);
    try {
      await (widget.repository as SecureTogetherPlayRepository)
          .requestSeatChange(_party.ref, choice, reason, const Uuid().v4());
      if (mounted) await _load();
    } catch (_) {
      if (mounted) setState(() => _error = '调座申请未提交成功，请重试');
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _reviewSeatChange(String ref, bool approve) async {
    if (_acting) return;
    setState(() => _acting = true);
    try {
      await (widget.repository as SecureTogetherPlayRepository)
          .reviewSeatChange(_party.ref, ref, approve);
      if (mounted) await _load();
    } catch (_) {
      if (mounted) setState(() => _error = '调座审核未成功，座位可能已变化，请刷新后重试');
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Widget _seatReviewCard(Map<String, dynamic> request) {
    final choice = request['choice'];
    String? target;
    if (choice case {'mode': 'random'}) {
      target = '系统随机分配';
    } else if (choice case {
      'mode': 'selected',
      'tableRef': final String ref,
      'seatIndex': final int seat,
    }) {
      final table = _party.tables.where((t) => t.ref == ref).firstOrNull;
      if (table != null && seat >= 0 && seat < table.capacity) {
        target = '${table.name} · ${seat + 1} 号';
      }
    }
    final requestRef = request['ref'] as String;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${request['name'] ?? '会员'}申请调座',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text('目标座位 · ${target ?? '座位已不可用'}'),
            Text(
              '申请原因 · ${request['reason']}',
              style: const TextStyle(color: Colors.white70, height: 1.5),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _ready
                      ? () => _reviewSeatChange(requestRef, false)
                      : null,
                  child: const Text('拒绝'),
                ),
                TextButton(
                  onPressed: _ready && target != null
                      ? () => _reviewSeatChange(requestRef, true)
                      : null,
                  child: const Text('批准'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardFlight(
    BuildContext context,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) {
    final source = direction == HeroFlightDirection.push ? from : to;
    TogetherAvailableRow? sourceRow;
    void findRow(Element element) {
      if (element.widget is TogetherAvailableRow) {
        sourceRow = element.widget as TogetherAvailableRow;
        return;
      }
      element.visitChildren(findRow);
    }

    (source as Element).visitChildren(findRow);
    final sourceParty = sourceRow?.party ?? widget.party;
    if (sourceParty.cardLayout == 'compact' || widget.fromStore) {
      return AnimatedBuilder(
        animation: animation,
        builder: (_, _) {
          final progress = Curves.easeInOut.transform(animation.value);
          return ClipRRect(
            borderRadius: BorderRadius.circular(22 * (1 - progress)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: 1 - progress,
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: TogetherAvailableRow(
                      party: sourceParty,
                      compactPreview: true,
                      onTap: () {},
                      edgeInset: false,
                      showHeading: false,
                      showAction: true,
                      blurFooter: false,
                      actionLabel: sourceRow?.actionLabel ?? '查看',
                    ),
                  ),
                ),
                Opacity(
                  opacity: progress,
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: TogetherAvailableRow(
                      party: sourceParty,
                      onTap: () {},
                      edgeInset: false,
                      showHeading: false,
                      expanded: true,
                      showAction: true,
                      blurFooter: false,
                      actionLabel: sourceParty.hasEnded ? '已结束' : '加入',
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }
    // Re-layout the small, cached card at the flight's actual width. Only its
    // poster grows; typography, footer height, avatars and controls keep their
    // logical size. No screenshot/FittedBox scales the entire composition.
    return AnimatedBuilder(
      animation: animation,
      child: IgnorePointer(
        child: TogetherAvailableRow(
          key: const ValueKey('together-card-flight-content'),
          party: sourceRow?.party ?? widget.party,
          onTap: () {},
          edgeInset: false,
          showHeading: false,
          expanded: true,
          showAction: true,
          blurFooter: false,
          actionLabel: sourceRow?.actionLabel ?? '加入',
        ),
      ),
      builder: (_, child) => ClipRRect(
        borderRadius: BorderRadius.circular(22 * (1 - animation.value)),
        child: child,
      ),
    );
  }

  void _changeReviewWeek(int direction) {
    final next = (_reviewWeek + direction).clamp(0, 1);
    if (next != _reviewWeek) setState(() => _reviewWeek = next);
  }

  String _reserveLabel(TogetherParty party) {
    if (party.admissionUsed) return '已入场';
    if (party.hasAdmissionTicket) return '已预定';
    if (party.activityCancelled) return '已取消';
    if (party.bookingStatus == 'paying') return '核对付款';
    if (party.bookingClosed) return '已截止';
    if (party.offerUnavailable) return '暂停预订';
    if (party.bookingUnavailable) return '待定桌';
    if (party.eligible == false) return '暂不可订';
    return switch (party.actionState) {
      TogetherJoinState.available => '预定',
      TogetherJoinState.pendingPayment when !party.pendingFreeConfirmation =>
        '继续付款',
      _ => party.actionLabel,
    };
  }

  Widget _personalQuote(TogetherParty party) {
    if (!party.useBookingQuote && party.eligible == false) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(
          '暂不符合报名条件\n${party.eligibilityReasons.join('\n')}',
          style: const TextStyle(color: legacyPink, height: 1.6),
        ),
      );
    }
    final total = party.personalQuoteLabel;
    if (total == null) return const SizedBox.shrink();
    final base = party.personalBasePriceMinor;
    final extra = party.ageSurchargeMinor ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(party.useBookingQuote ? '原单优惠前金额' : '本人优惠前金额'),
              ),
              Text(
                total,
                style: const TextStyle(
                  fontSize: 20,
                  color: Color(0xffd6c3aa),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (!party.useBookingQuote && base != null && extra > 0)
            Text(
              '入场费用 ¥${moneyCents(base)} + 年龄附加费 ¥${moneyCents(extra)}',
              style: const TextStyle(color: Colors.white70, height: 1.6),
            ),
        ],
      ),
    );
  }

  Future<void> _openTicket() async {
    await widget.onAdmission(_party);
    if (mounted) await _load();
  }

  VoidCallback? get _reserveAction {
    if (_ready && _party.hasActiveTicket) return _openTicket;
    if (!_canJoin) return null;
    return _party.bookingStatus == 'paying' ? _join : _reserve;
  }

  bool _checkSaleOpen() {
    if (!_party.bookingClosed) return true;
    setState(() {});
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('本场预定已截止')));
    return false;
  }

  Future<void> _reserve() async {
    if (!_checkSaleOpen()) return;
    final party = _party;
    final event = TogetherActivityInvite.fromParty(party);
    final poster = event.artwork;
    final proceed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xff2b2826),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  const Text(
                    '确认预定',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(sheet),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (poster != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox.square(
                        dimension: 72,
                        child: poster.startsWith('assets/')
                            ? Image.asset(
                                poster,
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter,
                              )
                            : CachedMediaImage(
                                poster,
                                alignment: Alignment.topCenter,
                                fit: BoxFit.cover,
                              ),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 5),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            event.schedule,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                        Text(
                          event.store,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 34, color: Colors.white12),
              _personalQuote(party),
              const Text(
                '$fridaySeatingRules\n配桌后可在「我的订单」查看卡座。',
                style: TextStyle(color: Colors.white70, height: 1.6),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: _reserveStyle,
                onPressed: () => Navigator.pop(sheet, true),
                child: Text(
                  party.pendingFreeConfirmation ? '确认报名' : '确认预定，去付款',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || proceed != true || party.ref != _party.ref) return;
    if (!_checkSaleOpen()) return;
    await _join();
  }

  static final _reserveStyle = FilledButton.styleFrom(
    backgroundColor: const Color(0xffd6c3aa),
    foregroundColor: const Color(0xff221d18),
    minimumSize: const Size(0, 48),
    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
  );

  Widget _sessionPicker() {
    final sessions = [
      (ref: _party.ref, startsAt: _party.startsAt),
      ..._party.sessions,
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    String label(DateTime date) =>
        '${date.year}年 ${togetherActivityDateLabel(date)}  '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '选择场次 · 共${sessions.length}场',
          style: const TextStyle(color: Colors.white70),
        ),
        DropdownButton<String>(
          key: const ValueKey('together-session-picker'),
          value: _party.ref,
          isExpanded: true,
          menuMaxHeight: 336,
          dropdownColor: const Color(0xff2b2826),
          items: [
            for (final session in sessions)
              DropdownMenuItem(
                value: session.ref,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label(session.startsAt),
                    style: TextStyle(
                      color: session.ref == _party.ref
                          ? legacyGold
                          : Colors.white,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
          ],
          onChanged: _loading || _acting
              ? null
              : (ref) {
                  if (ref != null && ref != _party.ref) _load(ref);
                },
        ),
      ],
    );
  }

  Widget _activityCard(BuildContext context) {
    final reviewRegistered = _reviewRegisteredWeeks.contains(_reviewWeek);
    final card = TogetherAvailableRow(
      key: _invitationReview ? ValueKey(_reviewWeek) : null,
      party: _party,
      onStore: () => openTogetherStore(
        context,
        party: _party,
        repository: widget.repository,
        onJoin: widget.onJoin,
        onAdmission: widget.onAdmission,
      ),
      onTap: () {},
      edgeInset: false,
      showHeading: false,
      expanded: true,
      showAction: true,
      blurFooter: false,
      kickerLabel: _invitationReview
          ? fridayInvitationReviewLabel(_reviewWeek)
          : _party.hasEnded
          ? '已结束'
          : _weekly || _party.sessions.isNotEmpty
          ? togetherActivityDateLabel(_party.startsAt)
          : _party.cardKicker ?? togetherActivityDateLabel(_party.startsAt),
      actionLabel: _invitationReview
          ? (reviewRegistered ? '已报名' : '报名')
          : _weekly && !_party.hasEnded
          ? _reserveLabel(_party)
          : switch (_party.actionState) {
              TogetherJoinState.joined => _party.admissionUsed ? '已入场' : '已报名',
              TogetherJoinState.cancelled => _party.actionLabel,
              _ when _party.hasEnded => '已结束',
              TogetherJoinState.available => '加入',
              _ => _party.actionLabel,
            },
      onAction: _invitationReview
          ? (_reviewWeek == 1 && _reviewBookings != null && !reviewRegistered
                ? _registerReview
                : null)
          : _weekly
          ? _reserveAction
          : _canJoin
          ? _join
          : null,
    );
    if (!_invitationReview) {
      if (!_weekly || _party.hasEnded) return card;
      final first = _loadedWeeks[widget.party.ref] ?? widget.party;
      final start = first.startsAt;
      final sessions = [
        for (final p in widget.feed)
          if (p.storeRef == first.storeRef && p.weeklyFriday && !p.hasEnded)
            (ref: p.ref, startsAt: p.startsAt),
        ...first.sessions,
      ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
      final next = sessions
          .where(
            (s) =>
                s.startsAt.isAfter(start) &&
                s.startsAt.weekday == DateTime.friday,
          )
          .firstOrNull;
      if (next == null) return card;
      final knownSecond =
          _loadedWeeks[next.ref] ??
          widget.feed.where((p) => p.ref == next.ref).firstOrNull;
      final second = knownSecond ?? first.scheduleAt(next);
      final onSecond = _party.ref == next.ref;
      return LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          Widget pageCard(TogetherParty event, bool selected) => SizedBox(
            width: width,
            child: selected
                ? card
                : ExcludeSemantics(
                    child: IgnorePointer(
                      child: TogetherAvailableRow(
                        party: event,
                        onTap: () {},
                        edgeInset: false,
                        showHeading: false,
                        expanded: true,
                        showAction: true,
                        blurFooter: false,
                        kickerLabel: togetherActivityDateLabel(event.startsAt),
                        actionLabel:
                            event.ref == next.ref && knownSecond == null
                            ? '查看'
                            : _reserveLabel(event),
                        onAction: () {},
                      ),
                    ),
                  ),
          );
          return NotificationListener<ScrollEndNotification>(
            onNotification: (notice) {
              if (notice.depth != 0 || notice.metrics.axis != Axis.horizontal) {
                return false;
              }
              final forward = notice.metrics.pixels > width / 2;
              if (_loading || forward == onSecond) return false;
              _load(forward ? next.ref : first.ref);
              return false;
            },
            child: SingleChildScrollView(
              key: const ValueKey('friday-week-scroll'),
              controller: _weeks,
              scrollDirection: Axis.horizontal,
              physics: _acting || _loading
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              child: Row(
                children: [
                  pageCard(first, !onSecond),
                  pageCard(second, onSecond),
                ],
              ),
            ),
          );
        },
      );
    }

    return Semantics(
      label: '活动场次',
      value: fridayInvitationReviewLabel(_reviewWeek),
      increasedValue: _reviewWeek == 0 ? fridayInvitationReviewLabel(1) : null,
      decreasedValue: _reviewWeek == 1 ? fridayInvitationReviewLabel(0) : null,
      onIncrease: _reviewWeek == 0 ? () => _changeReviewWeek(1) : null,
      onDecrease: _reviewWeek == 1 ? () => _changeReviewWeek(-1) : null,
      child: GestureDetector(
        key: const ValueKey('together-review-carousel'),
        onHorizontalDragStart: (_) => _reviewDrag = 0,
        onHorizontalDragUpdate: (details) => _reviewDrag += details.delta.dx,
        onHorizontalDragEnd: (_) {
          if (_reviewDrag.abs() >= 36) {
            _changeReviewWeek(_reviewDrag < 0 ? 1 : -1);
          }
        },
        child: ClipRect(
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 230),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) {
              final incoming = child.key == ValueKey(_reviewWeek);
              final direction = _reviewWeek == 1 ? 1.0 : -1.0;
              return SlideTransition(
                position: Tween(
                  begin: Offset(incoming ? direction : -direction, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              );
            },
            child: card,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final seat = _party.mySeat;
    final seatNotice = _party.autoSeatNotice;
    final posters = _party.detailPosters;
    final showPosters =
        posters.length > 1 ||
        (posters.isNotEmpty && posters.first != _party.cardCover);
    final motion =
        widget.entranceAnimation ?? const AlwaysStoppedAnimation(1.0);
    final contentOpacity = CurveTween(
      curve: const Interval(.5, 1, curve: Curves.easeOut),
    ).animate(motion);
    return KingEdgeBackGesture(
      onBack: () => Navigator.maybePop(context),
      child: Scaffold(
        backgroundColor: const Color(0xFF1C1C1E),
        bottomNavigationBar:
            _weekly &&
                !_invitationReview &&
                !_party.hasEnded &&
                !_party.activityCancelled
            ? SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 13, 18, 15),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xff373538))),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xffd6c3aa),
                            side: const BorderSide(color: Color(0xffa39480)),
                            minimumSize: const Size(0, 48),
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: !_ready || _party.bookingClosed
                              ? null
                              : () =>
                                    activity_sharing.showLiveActivityInvitation(
                                      context,
                                      _party,
                                    ),
                          icon: const Icon(Icons.shortcut_outlined, size: 21),
                          label: const Text(
                            '分享',
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          style: _reserveStyle,
                          onPressed: _reserveAction,
                          child: Text(_reserveLabel(_party)),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : null,
        body: Stack(
          children: [
            ListView(
              controller: _scroll,
              key: const ValueKey('together-expanded-scroll'),
              padding: EdgeInsets.zero,
              children: [
                Hero(
                  tag: togetherActivityHeroTag(_party.ref),
                  curve: Curves.linear,
                  reverseCurve: Curves.linear,
                  createRectTween: togetherActivityRectTween,
                  transitionOnUserGestures: true,
                  flightShuttleBuilder: _cardFlight,
                  placeholderBuilder: togetherActivityPlaceholder,
                  child: RepaintBoundary(
                    key: _cardBodyKey,
                    child: _activityCard(context),
                  ),
                ),
                if (_started)
                  FadeTransition(
                    opacity: contentOpacity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_error != null)
                          TextButton(
                            onPressed: _load,
                            child: Text('$_error · 重试'),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!_weekly && _party.sessions.isNotEmpty) ...[
                                _sessionPicker(),
                                const SizedBox(height: 16),
                              ],
                              if (!_invitationReview &&
                                  (!_party.displaysStoreBranding ||
                                      _party.participantCount >= 10)) ...[
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: TogetherStoreLogo(
                                    party: _party,
                                    size: 48,
                                  ),
                                  title: Text(_party.storeName),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => openTogetherStore(
                                    context,
                                    party: _party,
                                    repository: widget.repository,
                                    onJoin: widget.onJoin,
                                    onAdmission: widget.onAdmission,
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (_party.collaboratorHost &&
                                  !_party.hasAdmissionTicket &&
                                  _party.assignedTable != null) ...[
                                Text(
                                  '位置 ${_party.assignedTable} · 已加入 ${_party.participantCount}/${_party.capacity} 人',
                                  style: const TextStyle(
                                    color: Color(0xffd6c3aa),
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              if (!_invitationReview &&
                                  _loaded &&
                                  !_loading &&
                                  _party.state != TogetherJoinState.cancelled &&
                                  !_party.hasEnded)
                                _personalQuote(_party),
                              if (seatNotice != null &&
                                  _party.state != TogetherJoinState.cancelled &&
                                  !_party.activityCancelled &&
                                  !_party.hasEnded &&
                                  !_party.admissionUnavailable &&
                                  !_party.admissionUsed &&
                                  !_party.hasAssignedTable &&
                                  seat == null) ...[
                                if (_party.hasActiveTicket)
                                  const Text('我的卡座 · 待分配'),
                                Text(
                                  seatNotice,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              if (_weekly &&
                                  !_party.activityCancelled &&
                                  _party.bookingUnavailable &&
                                  !_party.bookingClosed &&
                                  !_party.hasAdmissionTicket &&
                                  _party.bookingStatus != 'paying') ...[
                                Text(
                                  _party.offerUnavailable
                                      ? '本场暂时停止预订，请稍后再试'
                                      : '门店确认桌台后开放预定',
                                ),
                                const SizedBox(height: 16),
                              ],
                              if (_party.activityCancelled)
                                Text(
                                  togetherCancellationNotice(context, _party),
                                  style: const TextStyle(
                                    color: Color(0xffd6c3aa),
                                    height: 1.6,
                                  ),
                                )
                              else if (_invitationReview)
                                TogetherInvitationReview(
                                  title: _party.theme,
                                  week: _reviewWeek,
                                  registered: _reviewRegisteredWeeks.contains(
                                    _reviewWeek,
                                  ),
                                  registrantAvatar: widget.viewerAvatar,
                                )
                              else if (_weekly)
                                FridayRoster(party: _party)
                              else
                                TogetherPublicRoster(
                                  party: _party,
                                  onInvite: _ready && !_party.scheduleOnly
                                      ? () => activity_sharing
                                            .showLiveActivityInvitation(
                                              context,
                                              _party,
                                            )
                                      : null,
                                ),
                              if (!_invitationReview &&
                                  _loaded &&
                                  showPosters) ...[
                                const SizedBox(height: 26),
                                TogetherPosters(
                                  key: ValueKey((
                                    _party.ref,
                                    posters.join('\n'),
                                  )),
                                  urls: posters,
                                ),
                              ],
                              if (_party.packageInfo case final info?) ...[
                                const SizedBox(height: 26),
                                TogetherActivitySection(
                                  title: '活动套餐',
                                  content: info.summary(homeLocale(context)),
                                ),
                              ],
                              if (_party.description.trim().isNotEmpty) ...[
                                const SizedBox(height: 26),
                                TogetherActivitySection(
                                  title: '活动介绍',
                                  content: _party.description,
                                ),
                              ],
                              if (!_invitationReview &&
                                  _party.hasAdmissionTicket &&
                                  (_weekly ||
                                      _party.admissionUnavailable ||
                                      _party.hasAssignedTable ||
                                      seat != null)) ...[
                                const SizedBox(height: 16),
                                Text(
                                  _party.admissionUnavailable
                                      ? '我的卡座 · 待门店确认'
                                      : seat == null
                                      ? '我的卡座 · ${_party.assignedTable ?? '待配桌'}'
                                      : '我的卡座 · ${seat.table.name} · ${seat.index + 1} 号',
                                ),
                                if (_party.autoSeating && seat != null)
                                  TogetherSeatCards(
                                    party: _party,
                                    onlyTable: seat.table,
                                    choice: TogetherSeatChoice.selected(
                                      seat.table.ref,
                                      seat.index,
                                    ),
                                  ),
                              ],
                              if (!_invitationReview &&
                                  _ready &&
                                  _party.hasActiveTicket &&
                                  seat != null &&
                                  widget.repository
                                      is SecureTogetherPlayRepository)
                                TextButton(
                                  onPressed: _party.seatChangePending
                                      ? null
                                      : _requestSeatChange,
                                  child: Text(
                                    _party.seatChangePending
                                        ? '调座申请审核中'
                                        : '申请调整座位',
                                  ),
                                ),
                              if (!_invitationReview &&
                                  !_party.hasEnded &&
                                  !_party.activityCancelled &&
                                  widget.repository
                                      is SecureTogetherPlayRepository)
                                for (final request in _party.seatRequests)
                                  _seatReviewCard(request),
                              if (!_invitationReview &&
                                  !_party.activityCancelled &&
                                  !_party.scheduleOnly &&
                                  widget.repository
                                      is TogetherRemovalRepository)
                                TextButton(
                                  onPressed: _loading || _acting
                                      ? null
                                      : () async {
                                          await Navigator.of(
                                            context,
                                          ).push<void>(
                                            MaterialPageRoute(
                                              builder: (_) => TogetherRemovalPage(
                                                partyRef: _party.ref,
                                                repository:
                                                    widget.repository
                                                        as TogetherRemovalRepository,
                                              ),
                                            ),
                                          );
                                          if (mounted) await _load();
                                        },
                                  child: const Text('查看本场参加者'),
                                ),
                              const SizedBox(height: 26),
                              Text(
                                _invitationReview
                                    ? '${fridayInvitationReviewLabel(_reviewWeek)} · 20:00–次日 02:00（演示）\n${_party.storeName}\n${_party.place}'
                                    : '${togetherTimeRange(_party)}\n${_party.storeName}\n${_party.place}',
                                style: const TextStyle(
                                  color: Colors.white60,
                                  fontSize: 15,
                                  height: 1.8,
                                ),
                              ),
                              if (!_invitationReview && _party.hasActiveTicket)
                                TextButton(
                                  onPressed: _ready ? _openTicket : null,
                                  child: const Text('查看已有入场券'),
                                ),
                              if (_party.rules.trim().isNotEmpty) ...[
                                const SizedBox(height: 26),
                                TogetherActivitySection(
                                  title: '参加须知',
                                  content: _party.rules,
                                ),
                              ],
                              if (_weekly || _invitationReview) ...[
                                const SizedBox(height: 26),
                                const TogetherActivitySection(
                                  title: '配桌规则',
                                  content: fridaySeatingRules,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const TogetherStatusBarShade(),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              right: 16,
              child: FadeTransition(
                opacity: contentOpacity,
                child: TogetherActivityClose(
                  source: _party.cardCover,
                  cardKey: _cardBodyKey,
                  scroll: _scroll,
                  motion: motion,
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
