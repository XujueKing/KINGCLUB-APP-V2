import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/design_system/king_components.dart';
import '../../../core/design_system/king_language.dart';
import '../../../core/formatters/money.dart';
import '../../../core/media/cached_media_image.dart';
import '../../../core/session/secure_session_store.dart';
import '../../auth/data/auth_repository_provider.dart';
import '../data/secure_together_play_repository.dart';
import '../data/together_feed.dart';
import '../data/together_play.dart';
import 'together_activity_page.dart';
import 'together_play_page.dart';

class MemberActivityReservationsPage extends StatelessWidget {
  const MemberActivityReservationsPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _background,
    appBar: kingAppBar(
      context: context,
      title: Text(_label(context, _RecordLabel.reservations)),
      backgroundColor: _background,
      foregroundColor: Colors.white,
      leading: KingBackButton(onPressed: onBack),
    ),
    body: const MemberActivityRecords(),
  );
}

class MemberActivityRecords extends StatefulWidget {
  const MemberActivityRecords({
    super.key,
    this.consumptionOnly = false,
    this.repository,
  });

  final bool consumptionOnly;
  final TogetherFeedRepository? repository;

  @override
  State<MemberActivityRecords> createState() => _MemberActivityRecordsState();
}

class _MemberActivityRecordsState extends State<MemberActivityRecords> {
  late final _repository =
      widget.repository ??
      SecureTogetherPlayRepository.secure(kingclubApiBaseUrl);
  late final StreamSubscription<void> _sessionChanges;
  List<TogetherParty> _items = [];
  String? _next;
  bool _loading = false, _failed = false;
  int _generation = 0;
  _ActivityStatus? _filter;

  @override
  void initState() {
    super.initState();
    _sessionChanges = SecureSessionStore.changes.stream.listen((_) {
      _generation++;
      _items = [];
      _next = null;
      _loading = false;
      unawaited(_load());
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _sessionChanges.cancel();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading || (more && _next == null)) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final result = await _repository.feed(
        view: TogetherFeedView.purchases,
        after: more ? _next : null,
      );
      if (!mounted || generation != _generation) return;
      final items = more ? [..._items] : <TogetherParty>[];
      final seen = items.map((party) => party.ref).toSet();
      items.addAll(
        result.items.where((party) => _included(party) && seen.add(party.ref)),
      );
      setState(() {
        _items = items;
        _next = result.next;
      });
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  bool _included(TogetherParty party) {
    if (party.bookingRef == null) return false;
    final status = party.bookingStatus;
    if (widget.consumptionOnly) {
      return (status == 'paid' || status == 'refunded') &&
          (party.bookingPayableMinor ?? 0) > 0;
    }
    return status == 'paid' || status == 'cancelled' || status == 'refunded';
  }

  @override
  Widget build(BuildContext context) {
    final filters = widget.consumptionOnly
        ? const [null, _ActivityStatus.confirmed, _ActivityStatus.refunded]
        : const [
            null,
            _ActivityStatus.upcoming,
            _ActivityStatus.finished,
            _ActivityStatus.cancelled,
          ];
    final visible = _items.where((party) {
      if (_filter == null) return true;
      final status = _status(party, widget.consumptionOnly);
      return status == _filter ||
          (_filter == _ActivityStatus.finished &&
              status == _ActivityStatus.attended) ||
          (_filter == _ActivityStatus.cancelled &&
              status == _ActivityStatus.refunded);
    });
    return Column(
      children: [
        Row(
          children: [
            for (final filter in filters)
              Expanded(
                child: TextButton(
                  onPressed: () => setState(() => _filter = filter),
                  style: TextButton.styleFrom(
                    foregroundColor: filter == _filter
                        ? _accent
                        : Colors.white60,
                    shape: const RoundedRectangleBorder(),
                  ),
                  child: Text(
                    filter == _ActivityStatus.finished
                        ? _label(context, _RecordLabel.completed)
                        : _label(context, filter?.label ?? _RecordLabel.all),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      decoration: filter == _filter
                          ? TextDecoration.underline
                          : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                for (final party in visible)
                  _ActivityRecordCard(
                    key: ValueKey('member-activity-${party.ref}'),
                    party: party,
                    consumptionOnly: widget.consumptionOnly,
                    onOpen: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => _ActivityRecordDetail(
                          party: party,
                          consumptionOnly: widget.consumptionOnly,
                        ),
                      ),
                    ),
                  ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_failed)
                  TextButton(
                    onPressed: () => _load(more: _next != null),
                    child: Text(_label(context, _RecordLabel.retry)),
                  )
                else if (_next != null)
                  TextButton(
                    onPressed: () => _load(more: true),
                    child: Text(_label(context, _RecordLabel.more)),
                  )
                else if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      _label(
                        context,
                        widget.consumptionOnly
                            ? _RecordLabel.noOrders
                            : _RecordLabel.noReservations,
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white60),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ActivityRecordCard extends StatelessWidget {
  const _ActivityRecordCard({
    super.key,
    required this.party,
    required this.consumptionOnly,
    required this.onOpen,
  });

  final TogetherParty party;
  final bool consumptionOnly;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final status = _status(party, consumptionOnly);
    return Card(
      color: _panel,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!consumptionOnly) _ActivityCover(party: party),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(party.theme, style: _titleStyle)),
                      const SizedBox(width: 10),
                      Text(
                        _label(context, status.label),
                        style: const TextStyle(color: _accent, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(togetherTimeRange(party), style: _metadata),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: Text(party.storeName, style: _metadata)),
                      if (consumptionOnly)
                        Text('¥${moneyCents(party.bookingPayableMinor!)}'),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right, color: _accent, size: 17),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityRecordDetail extends StatelessWidget {
  const _ActivityRecordDetail({
    required this.party,
    required this.consumptionOnly,
  });

  final TogetherParty party;
  final bool consumptionOnly;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _background,
    appBar: kingAppBar(
      context: context,
      title: Text(
        _label(
          context,
          consumptionOnly
              ? _RecordLabel.orderDetail
              : _RecordLabel.reservationDetail,
        ),
      ),
      backgroundColor: _background,
      foregroundColor: Colors.white,
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: _panel,
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ActivityCover(party: party),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _label(context, _status(party, consumptionOnly).label),
                      style: const TextStyle(color: _accent),
                    ),
                    const SizedBox(height: 8),
                    Text(party.theme, style: _titleStyle),
                    const Divider(height: 24),
                    _field(
                      context,
                      _RecordLabel.eventTime,
                      togetherTimeRange(party),
                    ),
                    _field(context, _RecordLabel.store, party.storeName),
                    if (party.place.isNotEmpty)
                      _field(context, _RecordLabel.address, party.place),
                    if (consumptionOnly)
                      _field(
                        context,
                        _RecordLabel.amount,
                        '¥${moneyCents(party.bookingPayableMinor!)}',
                      ),
                    _field(context, _RecordLabel.reference, party.bookingRef!),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (consumptionOnly &&
            party.hasAdmissionTicket &&
            !party.hasEnded &&
            !party.admissionUsed)
          FilledButton(
            onPressed: () => openInvitedTogetherActivity(
              context,
              party.ref,
              showTicket: true,
            ),
            child: Text(_label(context, _RecordLabel.ticket)),
          ),
        OutlinedButton(
          onPressed: () => openInvitedTogetherActivity(context, party.ref),
          child: Text(_label(context, _RecordLabel.activity)),
        ),
      ],
    ),
  );

  Widget _field(BuildContext context, _RecordLabel label, String value) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: Text(_label(context, label), style: _metadata),
            ),
            const SizedBox(width: 12),
            Expanded(flex: 3, child: Text(value, textAlign: TextAlign.end)),
          ],
        ),
      );
}

class _ActivityCover extends StatelessWidget {
  const _ActivityCover({required this.party});

  final TogetherParty party;

  @override
  Widget build(BuildContext context) {
    final source = party.detailPosters.firstOrNull;
    if (source == null) return const SizedBox.shrink();
    return AspectRatio(
      aspectRatio: 3.2,
      child: source.startsWith('assets/')
          ? Image.asset(
              source,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            )
          : CachedMediaImage(
              source,
              alignment: Alignment.topCenter,
              placeholder: const ColoredBox(color: _panel),
            ),
    );
  }
}

enum _ActivityStatus {
  confirmed(_RecordLabel.confirmed),
  upcoming(_RecordLabel.upcoming),
  attended(_RecordLabel.attended),
  finished(_RecordLabel.finished),
  cancelled(_RecordLabel.cancelled),
  refunded(_RecordLabel.refunded);

  const _ActivityStatus(this.label);
  final _RecordLabel label;
}

_ActivityStatus _status(TogetherParty party, bool consumptionOnly) {
  if (party.bookingStatus == 'refunded') return _ActivityStatus.refunded;
  if (party.bookingStatus == 'cancelled') return _ActivityStatus.cancelled;
  if (consumptionOnly) return _ActivityStatus.confirmed;
  if (party.admissionUsed) return _ActivityStatus.attended;
  return party.hasEnded ? _ActivityStatus.finished : _ActivityStatus.upcoming;
}

enum _RecordLabel {
  reservations('我的预约|My reservations|我的預約|การจองของฉัน'),
  reservationDetail('预约详情|Reservation details|預約詳情|รายละเอียดการจอง'),
  orderDetail('活动订单|Activity order|活動訂單|คำสั่งซื้อกิจกรรม'),
  all('全部|All|全部|ทั้งหมด'),
  upcoming('待参加|Upcoming|待參加|กำลังจะมาถึง'),
  confirmed('已付款|Paid|已付款|ชำระแล้ว'),
  attended('已参加|Attended|已參加|เข้าร่วมแล้ว'),
  finished('已结束|Ended|已結束|สิ้นสุดแล้ว'),
  completed('已完成|Completed|已完成|เสร็จสิ้น'),
  cancelled('已取消|Cancelled|已取消|ยกเลิกแล้ว'),
  refunded('已退款|Refunded|已退款|คืนเงินแล้ว'),
  retry(
    '暂时无法加载，点击重试|Could not load. Try again.|暫時無法載入，點擊重試|โหลดไม่ได้ ลองอีกครั้ง',
  ),
  more('加载更多|Load more|載入更多|โหลดเพิ่มเติม'),
  noOrders(
    '暂无活动消费订单|No paid activity orders|暫無活動消費訂單|ยังไม่มีคำสั่งซื้อกิจกรรม',
  ),
  noReservations(
    '暂无活动预约|No activity reservations|暫無活動預約|ยังไม่มีการจองกิจกรรม',
  ),
  eventTime('活动时间|Activity time|活動時間|เวลากิจกรรม'),
  store('活动门店|Venue|活動門店|สถานที่'),
  address('地址|Address|地址|ที่อยู่'),
  amount('报名金额|Registration amount|報名金額|ยอดลงทะเบียน'),
  reference('报名编号|Booking reference|報名編號|เลขที่จอง'),
  activity('查看活动|View activity|查看活動|ดูกิจกรรม'),
  ticket('查看入场券|View admission ticket|查看入場券|ดูบัตรเข้างาน');

  const _RecordLabel(this.text);
  final String text;
}

String _label(BuildContext context, _RecordLabel label) =>
    kingText(Localizations.localeOf(context), label.text.split('|'));

const _background = Color(0xFF121212);
const _panel = Color(0xFF202020);
const _accent = Color(0xFFD0C0A5);
const _metadata = TextStyle(color: Colors.white70, fontSize: 13);
const _titleStyle = TextStyle(
  color: Colors.white,
  fontSize: 17,
  fontWeight: FontWeight.w700,
);
