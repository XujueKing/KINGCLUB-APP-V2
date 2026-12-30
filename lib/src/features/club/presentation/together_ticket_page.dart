import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/design_system/king_components.dart';
import '../data/together_play.dart';
import 'legacy_club_components.dart';
import 'reservation_components.dart' show reservationText;
import 'together_date_picker.dart';
import 'together_play_page.dart';
import 'together_removal_page.dart';
import 'together_seat_cards.dart';

String togetherCancellationNotice(BuildContext context, TogetherParty party) {
  final status = party.myReceipt?.refundStatus ?? party.bookingRecordStatus;
  return reservationText(context, switch (status) {
    'review' => '退款待人工核对。请到「购买记录」查看进度。|Refund under review. Check Purchase history for updates.|退款待人工核對。請到「購買記錄」查看進度。|กำลังตรวจสอบการคืนเงิน ดูความคืบหน้าได้ที่ประวัติการซื้อ',
    'processing' || 'refunding' => '活动已取消，退款处理中。请到「购买记录」查看进度。|Activity cancelled. Refund pending. Check Purchase history for updates.|活動已取消，退款處理中。請到「購買記錄」查看進度。|ยกเลิกกิจกรรมแล้ว กำลังคืนเงิน ดูความคืบหน้าได้ที่ประวัติการซื้อ',
    'refunded' => '活动已取消。退款及抵扣退回详情请查看「购买记录」。|Activity cancelled. See Purchase history for refund and credit details.|活動已取消。退款及抵扣退回詳情請查看「購買記錄」。|ยกเลิกกิจกรรมแล้ว ดูรายละเอียดการคืนเงินและสิทธิ์ได้ที่ประวัติการซื้อ',
    _ => '活动已取消|Activity cancelled|活動已取消|ยกเลิกกิจกรรมแล้ว',
  });
}

/// Old ticket.wxml geometry, populated only by the selected member ticket.
class TogetherTicketPage extends StatefulWidget {
  const TogetherTicketPage({
    super.key,
    required this.party,
    this.reload,
    this.initialReadComplete = false,
    this.removalRepository,
    this.clock = DateTime.now,
  });
  final TogetherParty party;
  final Future<TogetherParty> Function(String ref, {required bool statusOnly})?
  reload;
  final bool initialReadComplete;
  final DateTime Function() clock;
  final TogetherRemovalRepository? removalRepository;

  @override
  State<TogetherTicketPage> createState() => _TogetherTicketPageState();
}

class _TogetherTicketPageState extends State<TogetherTicketPage>
    with WidgetsBindingObserver {
  bool _covered = false;
  late TogetherParty _party;
  bool _checking = false;
  bool _refreshFailed = false;
  int _generation = 0;
  Timer? _timer;

  bool get _codeExpired =>
      _party.admissionExpiresAt != null &&
      !widget.clock().toUtc().isBefore(_party.admissionExpiresAt!);

  bool get _expired =>
      _party.hasEnded || !widget.clock().toUtc().isBefore(_party.endsAtUtc);
  bool get _beforeStart => widget.clock().toUtc().isBefore(_party.startsAtUtc);
  bool get _finished =>
      _expired ||
      _party.admissionUsed ||
      _party.state == TogetherJoinState.cancelled;

  @override
  void initState() {
    super.initState();
    _party = widget.party;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _covered = lifecycle != null && lifecycle != AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    if (!_covered) {
      if (widget.initialReadComplete) {
        _schedule();
      } else {
        _refresh();
      }
    }
  }

  @override
  void didUpdateWidget(TogetherTicketPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.party != widget.party || oldWidget.reload != widget.reload) {
      _generation++;
      _timer?.cancel();
      _party = widget.party;
      _checking = false;
      _refreshFailed = false;
      if (!_covered) _refresh();
    }
  }

  void _schedule() {
    _timer?.cancel();
    if (_covered || _finished) return;
    final now = widget.clock().toUtc();
    final remaining = _party.endsAtUtc.difference(now);
    var delay = widget.reload != null && remaining > const Duration(seconds: 30)
        ? const Duration(seconds: 30)
        : remaining;
    final untilStart = _party.startsAtUtc.difference(now);
    if (untilStart > Duration.zero && untilStart < delay) delay = untilStart;
    final expiry = _party.admissionExpiresAt;
    if (!_refreshFailed && expiry != null && !_codeExpired) {
      var codeRemaining = expiry.difference(now);
      if (widget.reload != null &&
          expiry.isBefore(_party.endsAtUtc) &&
          codeRemaining > _renewBefore) {
        codeRemaining -= _renewBefore;
      }
      if (codeRemaining < delay) delay = codeRemaining;
    }
    _timer = Timer(delay, () {
      if (!mounted || _covered) return;
      setState(() {});
      if (!_finished) _refresh(periodic: true);
    });
  }

  static const _renewBefore = Duration(seconds: 15);

  Future<void> _refresh({bool periodic = false}) async {
    final reload = widget.reload;
    if (reload == null || _finished) {
      _schedule();
      return;
    }
    final expiry = _party.admissionExpiresAt;
    final reuseCode =
        periodic &&
        !_refreshFailed &&
        _party.admissionCode != null &&
        expiry != null &&
        expiry.isAfter(widget.clock().toUtc().add(_renewBefore));
    final statusOnly = reuseCode || (periodic && _beforeStart);
    final generation = ++_generation;
    _timer?.cancel();
    setState(() => _checking = !statusOnly || _refreshFailed);
    try {
      final updated = await reload(
        _party.ref,
        statusOnly: statusOnly,
      ).timeout(const Duration(seconds: 10));
      if (!mounted || generation != _generation || _covered) return;
      final expected = _party.ticketNumber ?? _party.bookingRef;
      if (updated.ref != widget.party.ref ||
          updated.storeRef != widget.party.storeRef ||
          (expected != null &&
              (updated.ticketNumber ?? updated.bookingRef) != expected)) {
        throw StateError('Ticket identity changed');
      }
      setState(() {
        _party =
            reuseCode &&
                updated.hasActiveTicket &&
                !updated.admissionUnavailable
            ? updated.withAdmission(
                number: updated.ticketNumber!,
                code: _party.admissionCode,
                expiresAt: expiry,
              )
            : updated;
        _refreshFailed = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation || _covered) return;
      setState(() => _refreshFailed = true);
    } finally {
      if (mounted && generation == _generation && !_covered) {
        setState(() => _checking = false);
        _schedule();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    _generation++;
    _timer?.cancel();
    setState(() {
      _covered = state != AppLifecycleState.resumed;
      _checking = false;
    });
    if (!_covered) _refresh();
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final party = _party;
    final unit = MediaQuery.sizeOf(context).width / 750;
    final columns = (party.capacity + 1) ~/ 2;
    final code = party.admissionCode;
    final codeAvailable =
        party.hasActiveTicket &&
        !party.admissionUnavailable &&
        !_beforeStart &&
        code != null &&
        code.isNotEmpty &&
        !_covered &&
        !_expired &&
        !_codeExpired &&
        !_checking &&
        !_refreshFailed;
    final codeStatus = _covered
        ? '入场码已遮盖'
        : party.admissionUsed
        ? '已入场'
        : party.activityCancelled
        ? togetherCancellationNotice(context, party)
        : party.bookingStatus == 'refunded'
        ? reservationText(context, '已退款|Refunded|已退款|คืนเงินแล้ว')
        : party.state == TogetherJoinState.cancelled
        ? togetherCancellationNotice(context, party)
        : _expired
        ? '已过期'
        : _checking
        ? '正在更新入场码'
        : _refreshFailed
        ? '入场码暂未更新'
        : party.admissionUnavailable
        ? '桌位待门店确认'
        : _beforeStart && party.hasActiveTicket
        ? '开场后显示入场码'
        : '入场码暂不可用';
    final seat = party.mySeat;
    final pendingPosition = _refreshFailed || party.admissionUnavailable;
    final showPosition = !pendingPosition && party.hasAdmissionTicket;
    return TogetherPositioningCard(
      tableName: pendingPosition
          ? '位置待确认'
          : showPosition
          ? seat?.table.name ?? party.assignedTable
          : null,
      seatNumber: showPosition && seat != null ? seat.index + 1 : null,
      seatNotice:
          showPosition &&
              party.hasActiveTicket &&
              !_expired &&
              seat == null &&
              !party.hasAssignedTable
          ? party.autoSeatNotice
          : null,
      time:
          '${party.startsAt.year}-${togetherCardTimeRange(party, markNextDay: true).replaceFirst('.', '-')}（北京时间）',
      title: party.theme,
      rules: party.rules,
      storeName: party.storeName,
      storeLogo: TogetherStoreLogo(party: party, size: 34 * unit),
      ticketNumber: party.ticketNumber,
      code: codeAvailable ? code : null,
      codeStatus: codeStatus,
      onReloadCode: _refreshFailed && !_covered && !_finished && !_checking
          ? _refresh
          : null,
      participants: showPosition && seat != null
          ? TogetherSeatCards(
              party: party,
              onlyTable: seat.table,
              choice: TogetherSeatChoice.selected(seat.table.ref, seat.index),
            )
          : !showPosition ||
                party.autoSeating ||
                party.tables.isNotEmpty ||
                columns == 0
          ? null
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: (columns * 74 - 4) * unit,
                child: TogetherParticipants(
                  party: party,
                  showCount: false,
                  seatSize: 70 * unit,
                  seatGap: 4 * unit,
                  iconHeight: 38 * unit,
                ),
              ),
            ),
      onParticipants: widget.removalRepository == null || _finished
          ? null
          : () async {
              await Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => TogetherRemovalPage(
                    partyRef: party.ref,
                    repository: widget.removalRepository!,
                  ),
                ),
              );
              if (mounted) await _refresh();
            },
    );
  }
}

class TogetherPositioningCard extends StatelessWidget {
  const TogetherPositioningCard({
    super.key,
    required this.tableName,
    this.seatNumber,
    this.seatNotice,
    required this.time,
    required this.title,
    required this.storeName,
    required this.storeLogo,
    this.rules = '',
    this.ticketNumber,
    this.code,
    this.codeStatus,
    this.onReloadCode,
    this.participants,
    this.onParticipants,
  });

  final String? tableName, ticketNumber, code, codeStatus, seatNotice;
  final int? seatNumber;
  final String time, title, storeName, rules;
  final Widget storeLogo;
  final Widget? participants;
  final VoidCallback? onReloadCode, onParticipants;

  @override
  Widget build(BuildContext context) {
    final unit = MediaQuery.sizeOf(context).width / 750;
    final activeCode = code;
    final safeTop = MediaQuery.paddingOf(context).top;
    final cardTop = (130 * unit).clamp(safeTop, double.infinity) + 89 * unit;
    TextStyle style(double size, [Color color = legacyGold]) =>
        togetherLegacyDateStyle(size * unit, color).copyWith(
          height: 40 / 28,
          fontFamily: Typography.material2021(
            platform: Theme.of(context).platform,
          ).white.bodyMedium?.fontFamily,
        );
    Widget line(String text, {Key? key}) =>
        Text(text, key: key, textAlign: TextAlign.center, style: style(28));
    return Scaffold(
      backgroundColor: const Color(0xFF12020C),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -.5),
            radius: 600 / 750,
            colors: [Color(0xFF470F24), Color(0xFF12020C)],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              top: cardTop,
              child: SingleChildScrollView(
                key: const ValueKey('together-ticket-scroll'),
                padding: EdgeInsets.only(
                  bottom: MediaQuery.paddingOf(context).bottom + 20,
                ),
                child: Column(
                  children: [
                    Container(
                      key: const ValueKey('together-ticket-sheet'),
                      width: 690 * unit,
                      padding: EdgeInsets.fromLTRB(
                        20 * unit,
                        50 * unit,
                        20 * unit,
                        80 * unit,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20 * unit),
                        // CSS circle 500rpx; the narrow side is the 690rpx width.
                        gradient: const RadialGradient(
                          center: Alignment.bottomRight,
                          radius: 500 / 690,
                          colors: [Color(0xFFAD016A), Color(0xFF5A1E80)],
                        ),
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 90 * unit,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                tableName ?? '待分配',
                                key: const ValueKey('together-ticket-table'),
                                style: TextStyle(
                                  fontFamily: tableName != null
                                      ? 'AaRuizhi'
                                      : null,
                                  color: Colors.white,
                                  fontSize:
                                      (tableName != null ? 110 : 40) * unit,
                                  height: .8,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 20 * unit),
                          line(
                            seatNumber == null
                                ? 'POSITIONING CARD'
                                : '我的席位 · $seatNumber 号',
                          ),
                          line(time),
                          if (seatNotice != null) line(seatNotice!),
                          SizedBox(height: 30 * unit),
                          ?participants,
                          SizedBox(height: 50 * unit),
                          Container(
                            key: const ValueKey('together-ticket-qr-frame'),
                            width: 440 * unit,
                            height: 440 * unit,
                            color: Colors.white,
                            padding: EdgeInsets.all(46 * unit),
                            child: activeCode != null
                                ? QrImageView(
                                    data: activeCode,
                                    padding: EdgeInsets.zero,
                                    errorCorrectionLevel: QrErrorCorrectLevel.H,
                                    backgroundColor: Colors.white,
                                    embeddedImage: const AssetImage(
                                      'assets/legacy/aa/kingLogo.png',
                                    ),
                                    embeddedImageStyle: QrEmbeddedImageStyle(
                                      size: Size(84 * unit, 84 * unit),
                                    ),
                                    semanticsLabel: '$title入场二维码',
                                  )
                                : Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          codeStatus ?? '入场码暂不可用',
                                          textAlign: TextAlign.center,
                                          style: style(
                                            30,
                                            const Color(0xFF5A1E80),
                                          ),
                                        ),
                                        if (onReloadCode != null)
                                          TextButton(
                                            onPressed: onReloadCode,
                                            child: const Text('重新加载'),
                                          ),
                                      ],
                                    ),
                                  ),
                          ),
                          SizedBox(height: 10 * unit),
                          if (ticketNumber?.isNotEmpty == true)
                            line(ticketNumber!),
                          line(title),
                          Row(
                            key: const ValueKey('together-ticket-store'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox.square(
                                dimension: 34 * unit,
                                child: storeLogo,
                              ),
                              SizedBox(width: 8 * unit),
                              Flexible(child: line(storeName)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (onParticipants != null)
                      TextButton(
                        onPressed: onParticipants,
                        child: const Text('查看本场参加者'),
                      ),
                    Container(
                      width: 650 * unit,
                      margin: EdgeInsets.symmetric(vertical: 40 * unit),
                      child: DefaultTextStyle(
                        style: style(26, const Color(0x99C9B69E)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 3),
                              child: Text('入场须知'),
                            ),
                            for (final notice
                                in rules.trim().isNotEmpty
                                    ? [rules]
                                    : const [
                                        '1、请衣着整洁、文明礼貌，尊重同桌。',
                                        '2、票券权益以活动说明为准，额外消费另付。',
                                        '3、请按活动时间出示入场码，过期作废。',
                                      ])
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Text(notice),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: safeTop,
              height: 56,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text('POSITIONING CARD', style: style(28)),
                  Positioned(
                    left: KingBackButton.leftOffset(context),
                    top: KingBackButton.safeAreaOffset.dy,
                    child: KingBackButton(
                      onPressed: () => Navigator.of(context).pop(),
                    ),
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
