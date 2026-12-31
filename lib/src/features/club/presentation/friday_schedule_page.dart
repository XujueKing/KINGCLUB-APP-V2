import 'package:flutter/material.dart';

import '../../auth/domain/auth_repository.dart';
import '../data/party_allocation.dart';
import '../data/reservation_products.dart';
import 'reservation_components.dart';
import 'party_allocation_page.dart';

typedef _Row = Map<String, dynamic>;

Map<String, _Row> _tables(_Row result) => {
  for (final t in reservationRows(result['tables'])) t['ref'] as String: t,
};

String _venueTime(_Row slot) {
  String local(String key) =>
      DateTime.parse(slot[key] as String)
          .toUtc()
          .add(const Duration(hours: 8))
          .toIso8601String()
          .replaceFirst('T', ' ');
  return '${local('startsAt').substring(0, 16)} – ${local('endsAt').substring(5, 16)}';
}

String _message(BuildContext c, Object error) => error is AuthFailure
    ? error.message
    : reservationText(
        c,
        '未取得最新排期，请重试|Could not load schedule. Retry.|未取得最新排期，請重試|โหลดตารางไม่ได้ โปรดลองอีกครั้ง',
      );

String _tableRequirement(BuildContext c, int count) => reservationText(
  c,
  '套餐须选 $count 桌|Select exactly $count tables for this package|套餐須選 $count 桌|แพ็กเกจนี้ต้องเลือก $count โต๊ะพอดี',
);

String _offerNotice(BuildContext c) => reservationText(
  c,
  '新预订已暂停。套餐可能已调整、停用，或门店发布资格有变化。请核对套餐和发布身份。|New bookings are paused. The package or store eligibility may have changed. Check the package and publishing account.|新預訂已暫停。套餐可能已調整、停用，或門店發布資格有變化。請核對套餐和發布身分。|หยุดรับจองใหม่ชั่วคราว แพ็กเกจอาจเปลี่ยนหรือหยุดขาย หรือสิทธิ์เผยแพร่ของร้านเปลี่ยนไป โปรดตรวจสอบแพ็กเกจและบัญชีผู้เผยแพร่',
);

class FridaySchedulePage extends StatefulWidget {
  const FridaySchedulePage({
    super.key,
    required this.storeRef,
    required this.storeName,
    this.call = callPartyAllocation,
    this.partyRef,
    this.hasSeating = false,
  });

  final String storeRef, storeName;
  final String? partyRef;
  final bool hasSeating;
  final PartyAllocationCall call;

  @override
  State<FridaySchedulePage> createState() => _FridayScheduleState();
}

class _FridayScheduleState extends State<FridaySchedulePage> {
  _Row? data;
  Object? error;
  bool busy = false;
  String? selectedSession;

  @override
  void initState() {
    super.initState();
    _request();
  }

  Future<void> _request({String action = 'friday', String? partyRef}) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.call({
        'storeRef': widget.storeRef,
        'action': action,
        'partyRef': ?partyRef,
      });
      if (mounted) setState(() => data = result);
    } catch (e) {
      if (mounted) {
        setState(() {
          data = null;
          error = e;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _confirmEnd({
    required String action,
    required String partyRef,
    required String title,
    required String description,
    required String keep,
    required String confirm,
  }) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: Text(reservationText(c, title)),
        content: Text(description),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(reservationText(c, keep)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: Text(reservationText(c, confirm)),
          ),
        ],
      ),
    );
    if (approved == true && mounted) {
      await _request(action: action, partyRef: partyRef);
    }
  }

  Future<void> _cancel(_Row slot) => _confirmEnd(
    action: 'cancelFriday',
    partyRef: slot['partyRef'] as String,
    title: '确认取消本场？|Cancel this session?|確認取消本場？|ยืนยันยกเลิกรอบนี้หรือไม่',
    description:
        '${widget.storeName} · ${slot['theme']}\n${_venueTime(slot)}\n\n'
        '${reservationText(context, '取消后将按原支付方式退款，并退回已用抵扣。实际到账以退款结果为准。|Payments will be refunded to the original method and deductions restored. Check the refund status for completion.|取消後將按原支付方式退款，並退回已用抵扣。實際到帳以退款結果為準。|ระบบจะคืนเงินผ่านช่องทางเดิมและคืนสิทธิ์ที่ใช้ โปรดตรวจสอบสถานะการคืนเงิน')}',
    keep: '保留场次|Keep session|保留場次|จัดงานต่อ',
    confirm: '确认取消并退款|Cancel and refund|確認取消並退款|ยกเลิกและคืนเงิน',
  );

  Future<void> _retire(String templateRef) => _confirmEnd(
    action: 'retireFriday',
    partyRef: templateRef,
    title: '确认结束失效系列？|End this inactive series?|確認結束失效系列？|ยืนยันจบชุดกิจกรรมที่หมดสิทธิ์นี้หรือไม่',
    description:
        '${widget.storeName}\n\n'
        '${reservationText(context, '结束后将释放未使用的桌位。已完成的订单和退款不受影响。重新发起时需重新选择套餐和桌台。|Unused tables will be released. Completed orders and refunds are unaffected. To start a new series, select a package and tables again.|結束後將釋放未使用的桌位。已完成的訂單和退款不受影響。重新發起時需重新選擇套餐和桌台。|ระบบจะคืนโต๊ะที่ยังไม่ได้ใช้ให้ว่าง โดยไม่กระทบคำสั่งซื้อที่เสร็จสิ้นแล้วและการคืนเงิน หากจะเริ่มชุดกิจกรรมใหม่ ต้องเลือกแพ็กเกจและโต๊ะอีกครั้ง')}',
    keep: '保留系列|Keep series|保留系列|เก็บชุดกิจกรรมไว้',
    confirm: '确认结束|End series|確認結束|ยืนยันจบชุดกิจกรรม',
  );

  Future<void> _choose(_Row slot) async {
    final result = await Navigator.of(context).push<_Row>(
      MaterialPageRoute(
        builder: (_) => _FridayTables(
          storeRef: widget.storeRef,
          slot: slot,
          initial: data!,
          call: widget.call,
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      data = result;
      error = null;
    });
  }

  @override
  Widget build(BuildContext c) {
    final slots = reservationRows(data?['slots'])
        .where(
          (s) => widget.partyRef == null || s['partyRef'] == widget.partyRef,
        )
        .toList();
    final active = slots.where((s) => s['cancelStatus'] == null).toList();
    final selected = active.any((r) => r['partyRef'] == selectedSession)
        ? selectedSession
        : active.firstOrNull?['partyRef'];
    final tables = data == null ? const <String, _Row>{} : _tables(data!);
    return reservationScaffold(
      c,
      title: widget.partyRef != null
          ? reservationText(c, '活动详情|Event details|活動詳情|รายละเอียดกิจกรรม')
          : reservationText(c, '周五排期|Friday schedule|週五排期|ตารางวันศุกร์'),
      actions: [
        IconButton(
          tooltip: reservationText(c, '刷新|Refresh|重新整理|รีเฟรช'),
          icon: const Icon(Icons.refresh),
          onPressed: busy ? null : _request,
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            widget.storeName,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            reservationText(
              c,
              '北京时间周四 12:00 统一配桌，之后报名自动补位。|Tables are assigned Thursday at 12:00 Beijing time. Later bookings fill open seats automatically.|北京時間週四 12:00 統一配桌，之後報名自動補位。|จัดโต๊ะวันพฤหัสบดี 12:00 น. เวลาปักกิ่ง การจองภายหลังจะเติมที่ว่างอัตโนมัติ',
            ),
            style: const TextStyle(color: Colors.white70, height: 1.5),
          ),
          const SizedBox(height: 16),
          if (busy && data == null)
            const Center(child: CircularProgressIndicator()),
          if (error != null) ...[
            Text(
              _message(c, error!),
              style: const TextStyle(color: Colors.redAccent),
            ),
            const SizedBox(height: 12),
            reservationButton(
              reservationText(c, '刷新排期|Refresh schedule|重新整理排期|รีเฟรชตาราง'),
              _request,
            ),
          ],
          if (data != null && slots.isEmpty && widget.partyRef != null)
            reservationPanel(
              Text(
                reservationText(
                  c,
                  '本场排期已变更，请返回刷新|Schedule changed. Go back and refresh.|本場排期已變更，請返回重新整理|ตารางเปลี่ยน โปรดย้อนกลับและโหลดใหม่',
                ),
              ),
            ),
          if (data != null && slots.isEmpty && widget.partyRef == null)
            reservationPanel(
              Text(
                reservationText(
                  c,
                  '本店暂无周五排期|No Friday sessions at this store|本店暫無週五排期|ยังไม่มีกิจกรรมวันศุกร์ที่ร้านนี้',
                ),
              ),
            ),
          if (active.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  for (final slot in active)
                    ChoiceChip(
                      showCheckmark: false,
                      selectedColor: const Color(0xff473c30),
                      backgroundColor: const Color(0xff202020),
                      side: BorderSide(
                        color: selected == slot['partyRef']
                            ? reservationGold
                            : Colors.transparent,
                      ),
                      label: Text(
                        _venueTime(slot)
                            .substring(5, 10)
                            .replaceAll('-', ' / '),
                        style: TextStyle(
                          color: selected == slot['partyRef']
                              ? reservationGold
                              : Colors.white70,
                        ),
                      ),
                      selected: slot['partyRef'] == selected,
                      onSelected: (_) => setState(
                        () => selectedSession = slot['partyRef'] as String,
                      ),
                    ),
                ],
              ),
            ),
          for (final slot in active)
            if (slot['partyRef'] == selected) _session(c, slot, tables),
          if (data?['retireTemplateRef'] case final String ref
              when ref.trim().isNotEmpty && widget.partyRef == null)
            TextButton(
              onPressed: busy ? null : () => _retire(ref),
              style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
              child: Text(
                reservationText(
                  c,
                  '结束失效系列|End inactive series|結束失效系列|จบชุดกิจกรรมที่หมดสิทธิ์',
                ),
                textAlign: TextAlign.center,
              ),
            ),
          if (slots.any((s) => s['cancelStatus'] != null)) ...[
            Text(
              reservationText(
                c,
                '取消记录|Cancelled sessions|取消記錄|ประวัติการยกเลิก',
              ),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            for (final slot in slots)
              if (slot['cancelStatus'] != null) _session(c, slot, tables),
          ],
        ],
      ),
    );
  }

  Widget _session(BuildContext c, _Row slot, Map<String, _Row> tables) {
    final names = (slot['tableRefs'] as List)
        .map((ref) => tables[ref]?['name'])
        .whereType<String>();
    final unavailable = reservationFlag(slot['bookingUnavailable']);
    final offerUnavailable = reservationFlag(slot['offerUnavailable']);
    final requiredTables = slot['requiredTableCount'] as int?;
    final confirmed = reservationFlag(slot['confirmed']);
    final cancelStatus = slot['cancelStatus'];
    return reservationPanel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.partyRef != null &&
              slot['theme'].toString().contains('卡颜')) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/legacy/aa/friday-cover.png',
                width: double.infinity,
                height: 160,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
            const SizedBox(height: 14),
          ],
          Text(
            _venueTime(slot),
            style: const TextStyle(
              fontSize: 15,
              color: reservationGold,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            slot['theme'] as String,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (cancelStatus == null) ...[
            reservationRow(
              reservationText(c, '已付款|Paid|已付款|ชำระแล้ว'),
              '${slot['paidCount']} / ${slot['capacity']}',
            ),
            reservationRow(
              reservationText(c, '付款中|Paying|付款中|กำลังชำระ'),
              '${slot['payingCount']}',
            ),
            reservationRow(
              reservationText(c, '预选桌台|Tables|預選桌台|โต๊ะที่เลือก'),
              names.isEmpty ? '—' : names.join(' · '),
            ),
          ],
          if (cancelStatus != null) ...[
            Text(
              reservationText(c, switch (cancelStatus) {
                'refunded' => '已取消 · 退款及抵扣退回完成|Cancelled · Refunds and deductions restored|已取消 · 退款及抵扣退回完成|ยกเลิกแล้ว · คืนเงินและสิทธิ์เรียบร้อย',
                'review' => '已取消 · 退款需人工核对，请将场次编号交给平台客服|Cancelled · Refund needs review. Send the event ID to support.|已取消 · 退款需人工核對，請將場次編號交給平台客服|ยกเลิกแล้ว · ต้องตรวจสอบการคืนเงิน กรุณาส่งรหัสรอบให้ฝ่ายบริการ',
                _ => '已取消 · 退款处理中|Cancelled · Refunds in progress|已取消 · 退款處理中|ยกเลิกแล้ว · กำลังคืนเงิน',
              }),
              style: const TextStyle(color: reservationGold),
            ),
            if (cancelStatus == 'review')
              SelectableText(slot['partyRef'] as String),
          ] else ...[
            if (widget.partyRef != null) ...[
              const Divider(color: Colors.white12, height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.groups_outlined,
                  color: reservationGold,
                ),
                title: Text(
                  reservationText(
                    c,
                    '报名名单与分座|Guests and seating|報名名單與分座|รายชื่อและที่นั่ง',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  if (widget.hasSeating || (slot['paidCount'] as int) > 0) {
                    await Navigator.push(
                      c,
                      MaterialPageRoute<bool>(
                        builder: (_) => PartyAllocationDetailPage(
                          storeRef: widget.storeRef,
                          partyRef: widget.partyRef!,
                          call: widget.call,
                        ),
                      ),
                    );
                    if (mounted) _request();
                  } else {
                    showModalBottomSheet<void>(
                      context: c,
                      builder: (c) => SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            reservationText(
                              c,
                              '暂无已付款顾客|No paid guests yet|暫無已付款顧客|ยังไม่มีแขกที่ชำระเงิน',
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
            if (requiredTables != null && !offerUnavailable)
              Text(
                _tableRequirement(c, requiredTables),
                style: const TextStyle(color: Colors.white70, height: 1.5),
              ),
            if (offerUnavailable || unavailable)
              Text(
                offerUnavailable
                    ? _offerNotice(c)
                    : reservationText(
                        c,
                        '桌台待定，暂不可预定|Table availability pending. Booking paused.|桌台待定，暫不可預訂|รอยืนยันโต๊ะ ยังไม่เปิดจอง',
                      ),
                style: const TextStyle(color: Colors.orangeAccent, height: 1.5),
              )
            else if (reservationFlag(slot['canConfigure']))
              Text(
                reservationText(c, '已开放预订|Bookings open|已開放預訂|เปิดให้จองแล้ว'),
                style: const TextStyle(color: reservationGold, height: 1.5),
              ),
            if (reservationFlag(slot['canConfigure'])) ...[
              const SizedBox(height: 12),
              reservationButton(
                reservationText(c, '选择桌台|Choose tables|選擇桌台|เลือกโต๊ะ'),
                busy ? null : () => _choose(slot),
                outline: true,
              ),
            ],
            if (confirmed) ...[
              const SizedBox(height: 12),
              Text(
                reservationText(
                  c,
                  '已确认开场|Session confirmed|已確認開場|ยืนยันจัดงานแล้ว',
                ),
                style: const TextStyle(color: reservationGold),
              ),
            ] else if (reservationFlag(slot['canConfirm'])) ...[
              const SizedBox(height: 12),
              Text(
                reservationText(
                  c,
                  '已付款不足 10 人，可确认开场。不操作也照常开场。|Fewer than 10 paid. Confirmation is optional. The session will still go ahead.|已付款不足 10 人，可確認開場。不操作也照常開場。|ชำระแล้วไม่ถึง 10 คน จะยืนยันหรือไม่ก็จัดงานตามปกติ',
                ),
                style: const TextStyle(color: Colors.white70, height: 1.5),
              ),
              const SizedBox(height: 12),
              reservationButton(
                reservationText(c, '确认开场|Confirm session|確認開場|ยืนยันจัดงาน'),
                busy
                    ? null
                    : () => _request(
                        action: 'confirmFriday',
                        partyRef: slot['partyRef'] as String,
                      ),
              ),
            ],
            if (reservationFlag(slot['canCancel']))
              Center(
                child: TextButton(
                  onPressed: busy ? null : () => _cancel(slot),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                  ),
                  child: Text(
                    reservationText(c, '取消本场|Cancel session|取消本場|ยกเลิกรอบนี้'),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _FridayTables extends StatefulWidget {
  const _FridayTables({
    required this.storeRef,
    required this.slot,
    required this.initial,
    required this.call,
  });
  final String storeRef;
  final _Row slot, initial;
  final PartyAllocationCall call;

  @override
  State<_FridayTables> createState() => _FridayTablesState();
}

class _FridayTablesState extends State<_FridayTables> {
  late _Row currentSlot = widget.slot;
  late final tables = _tables(widget.initial);
  late final unavailable = Set<String>.from(
    widget.slot['unavailableTableRefs'],
  );
  late final selected = Set<String>.from(widget.slot['tableRefs'])
    ..retainAll(tables.keys)
    ..removeAll(unavailable);
  late bool more = reservationFlag(widget.initial['hasMoreTables']);
  int page = 0;
  bool busy = false;
  Object? error;

  Future<void> _request({required bool save}) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.call({
        'storeRef': widget.storeRef,
        'action': save ? 'configureFriday' : 'friday',
        if (save) ...{
          'partyRef': widget.slot['partyRef'],
          'tableRefs': selected.toList(),
        } else
          'tablePage': page + 1,
      });
      if (!mounted) return;
      if (save) {
        Navigator.pop(context, result);
        return;
      }
      final slot = reservationRows(result['slots']).firstWhere(
        (s) => s['partyRef'] == widget.slot['partyRef'],
        orElse: () => const {},
      );
      if (!reservationFlag(slot['canConfigure'])) {
        Navigator.pop(context, result);
        return;
      }
      setState(() {
        currentSlot = slot;
        tables.addAll(_tables(result));
        unavailable.addAll(List<String>.from(slot['unavailableTableRefs']));
        selected.removeAll(unavailable);
        more = reservationFlag(result['hasMoreTables']);
        page++;
      });
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final rows = tables.values.toList();
    final seats = selected.fold<int>(
      0,
      (n, ref) => n + (tables[ref]!['capacity'] as int),
    );
    final capacity = currentSlot['capacity'] as int;
    final opensBookings = reservationFlag(currentSlot['bookingUnavailable']);
    final requiredTables = currentSlot['requiredTableCount'] as int?;
    final limit = requiredTables ?? 30;
    final enoughTables = requiredTables == null
        ? selected.isNotEmpty && selected.length <= limit
        : selected.length == requiredTables;
    return reservationScaffold(
      c,
      title: reservationText(c, '选择桌台|Choose tables|選擇桌台|เลือกโต๊ะ'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              _venueTime(currentSlot),
              style: const TextStyle(color: reservationGold),
            ),
          ),
          if (reservationFlag(currentSlot['offerUnavailable']))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                _offerNotice(c),
                style: const TextStyle(color: Colors.orangeAccent, height: 1.5),
              ),
            ),
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Text(
                      reservationText(
                        c,
                        '本店暂无可选桌台|No tables available|本店暫無可選桌台|ไม่มีโต๊ะให้เลือก',
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (c, box) {
                      final width = box.maxWidth - 32;
                      final columns =
                          width < 318 ||
                              MediaQuery.textScalerOf(c).scale(14) > 18
                          ? 1
                          : 2;
                      return SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: List.generate(rows.length + (more ? 1 : 0), (
                            index,
                          ) {
                            if (index == rows.length) {
                              return TextButton(
                                onPressed: busy
                                    ? null
                                    : () => _request(save: false),
                                child: Text(
                                  reservationText(
                                    c,
                                    '加载更多桌台|More tables|載入更多桌台|โหลดโต๊ะเพิ่ม',
                                  ),
                                ),
                              );
                            }
                            final row = rows[index], ref = row['ref'] as String;
                            final taken = unavailable.contains(ref);
                            final checked = selected.contains(ref);
                            return SizedBox(
                              width: (width - 10 * (columns - 1)) / columns,
                              child: Material(
                                color: Colors.transparent,
                                child: CheckboxListTile(
                                  key: ValueKey('friday-table-$ref'),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  tileColor: checked
                                      ? const Color(0xff39322b)
                                      : const Color(0xff202020),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                    side: BorderSide(
                                      color: checked
                                          ? reservationGold
                                          : Colors.white10,
                                    ),
                                  ),
                                  value: checked,
                                  activeColor: reservationGold,
                                  checkColor: Colors.black,
                                  title: Text(
                                    row['name'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    taken
                                        ? reservationText(
                                            c,
                                            '该时段已占用|In use for this session|該時段已佔用|ไม่ว่างในช่วงนี้',
                                          )
                                        : '${row['capacity']} ${reservationText(c, '座|seats|席|ที่นั่ง')}',
                                  ),
                                  onChanged:
                                      busy ||
                                          taken ||
                                          (!checked && selected.length >= limit)
                                      ? null
                                      : (v) => setState(() {
                                          v == true
                                              ? selected.add(ref)
                                              : selected.remove(ref);
                                          error = null;
                                        }),
                                ),
                              ),
                            );
                          }),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (error != null)
            Text(
              _message(c, error!),
              style: const TextStyle(color: Colors.redAccent),
            ),
          if (requiredTables != null) ...[
            Text(
              _tableRequirement(c, requiredTables),
              textAlign: TextAlign.center,
              style: const TextStyle(color: reservationGold),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            '${selected.length}/$limit ${reservationText(c, '桌|tables|桌|โต๊ะ')}  ·  $seats/$capacity ${reservationText(c, '座|seats|席|ที่นั่ง')}',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          reservationButton(
            reservationText(
              c,
              opensBookings
                  ? '保存并开放预订|Save and open bookings|儲存並開放預訂|บันทึกและเปิดจอง'
                  : '保存桌台变更|Save table changes|儲存桌台變更|บันทึกการเปลี่ยนโต๊ะ',
            ),
            busy ||
                    !enoughTables ||
                    seats < capacity ||
                    reservationFlag(currentSlot['offerUnavailable'])
                ? null
                : () => _request(save: true),
          ),
        ],
      ),
    );
  }
}
