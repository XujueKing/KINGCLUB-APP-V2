import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/design_system/king_components.dart';
import '../../../core/design_system/king_language.dart';
import '../../../core/design_system/king_member_records.dart';
import '../../../core/formatters/money.dart';
import '../../../core/media/cached_media_image.dart';
import '../../../core/session/secure_session_store.dart';
import '../../auth/data/auth_repository_provider.dart';
import '../data/secure_together_play_repository.dart';
import '../data/together_feed.dart';
import '../data/together_play.dart';
import 'reservation_discovery_page.dart';
import 'together_activity_page.dart';
import 'together_booking_page.dart';
import 'together_receipt_details.dart';

class MemberActivityReservationsPage extends StatelessWidget {
  const MemberActivityReservationsPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: memberRecordsBackground,
    appBar: kingAppBar(
      context: context,
      title: Text(_label(context, _RecordLabel.reservations)),
      backgroundColor: memberRecordsBackground,
      foregroundColor: Colors.white,
      leading: KingBackButton(onPressed: onBack),
    ),
    body: Column(
      children: [
        ListTile(
          leading: const Icon(
            Icons.event_seat_outlined,
            color: memberRecordsAccent,
          ),
          title: Text(switch (Localizations.localeOf(context).languageCode) {
            'zh' => '门店订位与定金',
            'th' => 'การจองโต๊ะและเงินมัดจำ',
            _ => 'Table reservations and deposits',
          }),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => const MemberReservationsPage()),
          ),
        ),
        const Expanded(child: MemberActivityRecords()),
      ],
    ),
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
    if (party.activityCancelled) {
      return !widget.consumptionOnly || (party.bookingPayableMinor ?? 0) > 0;
    }
    final status = party.bookingStatus;
    if (widget.consumptionOnly) {
      if (status == 'pending' || status == 'paying') {
        return (status == 'paying' || !party.bookingClosed) &&
            party.bookingPayableMinor != null;
      }
      return (status == 'paid' || status == 'refunded') &&
          (party.bookingPayableMinor ?? 0) > 0;
    }
    return status == 'paid' || status == 'cancelled' || status == 'refunded';
  }

  @override
  Widget build(BuildContext context) {
    final filters = widget.consumptionOnly
        ? const [
            null,
            _ActivityStatus.pending,
            _ActivityStatus.confirmed,
            _ActivityStatus.refunded,
          ]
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
          (_filter == _ActivityStatus.pending &&
              status == _ActivityStatus.paying) ||
          (_filter == _ActivityStatus.finished &&
              status == _ActivityStatus.attended) ||
          (status == _ActivityStatus.refunding &&
              (_filter == _ActivityStatus.refunded ||
                  _filter == _ActivityStatus.cancelled)) ||
          (_filter == _ActivityStatus.cancelled &&
              status == _ActivityStatus.refunded);
    });
    return Column(
      children: [
        MemberRecordFilters(
          selected: filters.indexOf(_filter),
          onSelected: (index) => setState(() => _filter = filters[index]),
          labels: [
            for (final filter in filters)
              _label(context, switch (filter) {
                _ActivityStatus.finished => _RecordLabel.completed,
                _ActivityStatus.refunded => _RecordLabel.refunds,
                _ => filter?.label ?? _RecordLabel.all,
              }),
          ],
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 13, 16, 24),
              children: [
                for (final party in visible)
                  _ActivityRecordCard(
                    key: ValueKey('member-activity-${party.ref}'),
                    party: party,
                    consumptionOnly: widget.consumptionOnly,
                    onOpen: () async {
                      final repository = _repository;
                      if (party.bookingRecordStatus == 'paying' &&
                          repository is SecureTogetherPlayRepository) {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => TogetherBookingPage(
                              party: party,
                              repository: repository,
                            ),
                          ),
                        );
                        if (mounted) await _load();
                        return;
                      }
                      if (party.bookingRecordStatus == 'pending') {
                        await openInvitedTogetherActivity(context, party.ref);
                        if (mounted) await _load();
                        return;
                      }
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => _ActivityRecordDetail(
                            party: party,
                            consumptionOnly: widget.consumptionOnly,
                          ),
                        ),
                      );
                      if (mounted && party.hasActiveTicket) await _load();
                    },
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
    final badge = MemberRecordStatus(
      _statusLabel(context, status, party),
      muted:
          status != _ActivityStatus.confirmed &&
          status != _ActivityStatus.upcoming,
    );
    final venue = MemberRecordVenue(party.storeName, logo: party.storeLogo);
    final time = _schedule(context, party);
    final poster = party.detailPosters.firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: consumptionOnly
          ? MemberConsumptionCard(
              title: party.theme,
              time: time,
              venue: venue,
              status: badge,
              amountLabel: _label(
                context,
                party.myReceipt == null
                    ? _RecordLabel.amount
                    : _RecordLabel.paidAmount,
              ),
              amount:
                  '¥${moneyCents(party.myReceipt?.paidMinor ?? party.bookingPayableMinor!)}',
              onTap: onOpen,
            )
          : MemberRecordPanel(
              padding: EdgeInsets.zero,
              onTap: onOpen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (poster != null)
                    AspectRatio(
                      aspectRatio: 3.25,
                      child: _ActivityCover(poster),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(15, 12, 15, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                party.theme,
                                style: memberRecordTitle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Align(
                                alignment: Alignment.topRight,
                                child: badge,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(time, style: memberRecordMetadata),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Expanded(child: venue),
                            const SizedBox(width: 8),
                            memberRecordChevron,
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
  Widget build(BuildContext context) {
    final status = _status(party, consumptionOnly);
    final poster = party.detailPosters.firstOrNull;
    final amount = party.bookingPayableMinor;
    return Scaffold(
      backgroundColor: memberRecordsBackground,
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
        backgroundColor: memberRecordsBackground,
        foregroundColor: Colors.white,
        leading: KingBackButton(onPressed: () => Navigator.of(context).pop()),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 24),
        children: [
          MemberRecordPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MemberRecordHeading(
                  title: party.theme,
                  status: MemberRecordStatus(
                    _statusLabel(context, status, party),
                    muted:
                        status != _ActivityStatus.upcoming &&
                        status != _ActivityStatus.confirmed,
                  ),
                  venue: MemberRecordVenue(
                    party.storeName,
                    logo: party.storeLogo,
                  ),
                  poster: !consumptionOnly && poster != null
                      ? _ActivityCover(poster, alignment: Alignment.topCenter)
                      : null,
                ),
                const SizedBox(height: 6),
                const Divider(height: 18, color: memberRecordsLine),
                MemberRecordField(
                  _label(context, _RecordLabel.eventTime),
                  _schedule(context, party),
                ),
                if (!consumptionOnly && party.place.isNotEmpty)
                  MemberRecordField(
                    _label(context, _RecordLabel.address),
                    party.place,
                  ),
                if (amount != null)
                  MemberRecordField(
                    _label(context, _RecordLabel.amount),
                    amount == 0
                        ? _label(context, _RecordLabel.free)
                        : '¥${moneyCents(amount)}',
                  ),
                if (party.myReceipt case final receipt?) ...[
                  MemberRecordField(
                    _label(context, _RecordLabel.paidAmount),
                    '¥${moneyCents(receipt.paidMinor)}',
                  ),
                  TogetherReceiptDetails(
                    party: party,
                    receipt: receipt,
                    showOrderInfo: false,
                  ),
                ],
              ],
            ),
          ),
          if (party.hasActiveTicket &&
              !consumptionOnly &&
              amount != null &&
              amount > 0) ...[
            const SizedBox(height: 12),
            MemberRecordPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _label(context, _RecordLabel.admission),
                    style: memberRecordTitle,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _label(context, _RecordLabel.admissionHint),
                    style: memberRecordMetadata.copyWith(
                      fontSize: 13,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          MemberRecordPanel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: MemberRecordField(
              _label(context, _RecordLabel.reference),
              party.bookingRef!,
            ),
          ),
          if (!party.activityCancelled) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: memberRecordsAccent,
                side: const BorderSide(color: memberRecordsLine),
                minimumSize: const Size(0, 45),
              ),
              onPressed: () => openInvitedTogetherActivity(context, party.ref),
              child: Text(_label(context, _RecordLabel.activity)),
            ),
          ],
        ],
      ),
      bottomNavigationBar: consumptionOnly && party.hasActiveTicket
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: memberRecordsAccent,
                  foregroundColor: const Color(0xFF1D1812),
                  minimumSize: const Size(0, 45),
                ),
                onPressed: () => openInvitedTogetherActivity(
                  context,
                  party.ref,
                  showTicket: true,
                ),
                child: Text(_label(context, _RecordLabel.ticket)),
              ),
            )
          : null,
    );
  }
}

class _ActivityCover extends StatelessWidget {
  const _ActivityCover(this.source, {this.alignment = const Alignment(0, -.4)});

  final String source;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => source.startsWith('assets/')
      ? Image.asset(source, fit: BoxFit.cover, alignment: alignment)
      : CachedMediaImage(
          source,
          alignment: alignment,
          placeholder: const ColoredBox(color: memberRecordsPanel),
        );
}

String _schedule(BuildContext context, TogetherParty party) {
  final start = party.startsAt.toLocal();
  final end = party.endsAt.toLocal();
  final material = MaterialLocalizations.of(context);
  final from = memberRecordDate(context, start);
  final endTime = material.formatTimeOfDay(
    TimeOfDay.fromDateTime(end),
    alwaysUse24HourFormat: true,
  );
  if (DateUtils.isSameDay(start, end)) return '$from–$endTime';
  final nextDay = DateTime(start.year, start.month, start.day + 1);
  if (!DateUtils.isSameDay(nextDay, end)) {
    return '$from–${memberRecordDate(context, end)}';
  }
  final nextDayText = _label(context, _RecordLabel.nextDay);
  return '$from–$nextDayText$endTime';
}

enum _ActivityStatus {
  pending(_RecordLabel.pending),
  paying(_RecordLabel.paying),
  confirmed(_RecordLabel.confirmed),
  upcoming(_RecordLabel.upcoming),
  attended(_RecordLabel.attended),
  finished(_RecordLabel.finished),
  cancelled(_RecordLabel.cancelled),
  refunding(_RecordLabel.refunding),
  refunded(_RecordLabel.refunded);

  const _ActivityStatus(this.label);
  final _RecordLabel label;
}

String _statusLabel(
  BuildContext context,
  _ActivityStatus status,
  TogetherParty party,
) {
  final receipt = party.myReceipt;
  if (receipt?.refundStatus == 'review') {
    return _label(context, _RecordLabel.review);
  }
  if (receipt != null &&
      receipt.refundStatus == 'refunded' &&
      receipt.refundMinor == 0) {
    if (receipt.couponRestored || (receipt.returnedCoins ?? 0) > 0) {
      return _label(context, _RecordLabel.restored);
    }
    return _label(
      context,
      receipt.compensationMinor != null
          ? _RecordLabel.removed
          : _RecordLabel.cancelled,
    );
  }
  return _label(context, status.label);
}

_ActivityStatus _status(TogetherParty party, bool consumptionOnly) {
  if (party.myReceipt?.refundStatus == 'review' ||
      party.myReceipt?.refundStatus == 'processing') {
    return _ActivityStatus.refunding;
  }
  final status = party.bookingRecordStatus;
  if (status == 'pending') return _ActivityStatus.pending;
  if (status == 'paying') return _ActivityStatus.paying;
  if (status == 'refunding') return _ActivityStatus.refunding;
  if (status == 'refunded') return _ActivityStatus.refunded;
  if (status == 'cancelled') return _ActivityStatus.cancelled;
  if (consumptionOnly) return _ActivityStatus.confirmed;
  if (party.admissionUsed) return _ActivityStatus.attended;
  return party.hasEnded ? _ActivityStatus.finished : _ActivityStatus.upcoming;
}

enum _RecordLabel {
  pending('待付款|Pending|待付款|รอชำระเงิน'),
  paying('付款核对中|Verifying payment|付款核對中|ตรวจสอบการชำระเงิน'),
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
  refunds('退款|Refunds|退款|การคืนเงิน'),
  review('退款待人工核对|Refund under review|退款待人工核對|รอตรวจสอบการคืนเงิน'),
  removed('已移除|Removed|已移除|ถูกลบออกแล้ว'),
  restored('权益已退回|Benefits restored|權益已退回|คืนสิทธิ์แล้ว'),
  paidAmount('实付金额|Amount paid|實付金額|ยอดที่ชำระจริง'),
  refunding('退款中|Refund pending|退款中|กำลังคืนเงิน'),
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
  address('活动地址|Activity address|活動地址|ที่อยู่'),
  free('免费|Free|免費|ฟรี'),
  nextDay('次日|Next day |次日|วันถัดไป '),
  admission('卡座与入场券|Table and admission|卡座與入場券|โต๊ะและบัตรเข้างาน'),
  admissionHint(
    '入场信息公布后，可在「我的订单」查看付费活动的入场券。|Once available, admission for paid activities appears in My orders.|入場資訊公布後，可在「我的訂單」查看付費活動的入場券。|ดูบัตรเข้างานกิจกรรมแบบชำระเงินได้ในคำสั่งซื้อของฉันเมื่อเปิดให้ใช้งาน',
  ),
  amount('报名金额|Registration amount|報名金額|ยอดลงทะเบียน'),
  reference('报名编号|Booking reference|報名編號|เลขที่จอง'),
  activity('查看活动|View activity|查看活動|ดูกิจกรรม'),
  ticket('查看入场券|View admission ticket|查看入場券|ดูบัตรเข้างาน');

  const _RecordLabel(this.text);
  final String text;
}

String _label(BuildContext context, _RecordLabel label) =>
    kingText(Localizations.localeOf(context), label.text.split('|'));
