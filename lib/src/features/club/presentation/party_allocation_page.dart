import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../auth/domain/auth_repository.dart';
import '../data/party_allocation.dart';
import '../data/reservation_products.dart';
import '../data/together_play.dart' show togetherAutoSeatTime;
import 'party_receivables_page.dart';
import 'reservation_components.dart';
import 'together_activity_page.dart';

class PartyAllocationPage extends StatefulWidget {
  const PartyAllocationPage({
    super.key,
    required this.storeRef,
    this.call = callPartyAllocation,
    this.onSchedule,
  });
  final String storeRef;
  final VoidCallback? onSchedule;
  final PartyAllocationCall call;
  @override
  State<PartyAllocationPage> createState() => _AllocationListState();
}

class _AllocationListState extends State<PartyAllocationPage> {
  int _page = 0;
  late Future<Map<String, dynamic>> _future = _load();
  Future<Map<String, dynamic>> _load() => widget.call({
    'action': 'workspace',
    'storeRef': widget.storeRef,
    'page': _page,
  });
  @override
  Widget build(BuildContext c) => reservationScaffold(
    c,
    title: reservationText(c, '活动分座|Activity seating|活動分座|จัดที่นั่งกิจกรรม'),
    actions: [
      PartyReceivablesAction(storeRef: widget.storeRef, call: widget.call),
    ],
    body: FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (c, s) {
        if (s.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() {
                _future = _load();
              }),
              child: Text(reservationText(c, '重试|Retry|重試|ลองอีกครั้ง')),
            ),
          );
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final rows = reservationRows(s.data!['items']);
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (widget.onSchedule != null)
              reservationPanel(
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.event_repeat,
                    color: reservationGold,
                  ),
                  title: Text(
                    reservationText(
                      c,
                      '周五排期|Friday schedule|週五排期|ตารางวันศุกร์',
                    ),
                  ),
                  subtitle: Text(
                    reservationText(
                      c,
                      '查看场次、预留卡座与开售|Sessions, tables and sales|查看場次、預留卡座與開售|รอบ โต๊ะ และการเปิดจอง',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: widget.onSchedule,
                ),
              ),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  reservationText(
                    c,
                    '暂无可安排的商家活动|No merchant activities to allocate|暫無可安排的商家活動|ยังไม่มีกิจกรรมให้จัดที่นั่ง',
                  ),
                ),
              ),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: reservationPanel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${row['theme']}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        reservationDate(row['startsAt']),
                        style: const TextStyle(color: Colors.white60),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${row['tableCount']} ${reservationText(c, '桌|tables|桌|โต๊ะ')} · ${row['paidCount']} ${reservationText(c, '人已付款|paid guests|人已付款|คนชำระแล้ว')}',
                      ),
                      const SizedBox(height: 16),
                      reservationButton(
                        reservationText(c, '查看分座|View seating|查看分座|ดูที่นั่ง'),
                        () async {
                          final cancelled = await Navigator.of(c).push(
                            MaterialPageRoute<bool>(
                              builder: (_) => PartyAllocationDetailPage(
                                storeRef: widget.storeRef,
                                partyRef: '${row['ref']}',
                                call: widget.call,
                              ),
                            ),
                          );
                          if (cancelled != true || !mounted) return;
                          setState(() {
                            if (_page > 0 && rows.length == 1) _page--;
                            _future = _load();
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                reservationText(
                                  context,
                                  '活动已取消|Activity cancelled|活動已取消|ยกเลิกกิจกรรมแล้ว',
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            if (_page > 0 || reservationFlag(s.data!['hasMore']))
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _page == 0
                        ? null
                        : () => setState(() {
                            _page--;
                            _future = _load();
                          }),
                    child: Text(
                      reservationText(c, '上一页|Previous|上一頁|ก่อนหน้า'),
                    ),
                  ),
                  TextButton(
                    onPressed: !reservationFlag(s.data!['hasMore'])
                        ? null
                        : () => setState(() {
                            _page++;
                            _future = _load();
                          }),
                    child: Text(reservationText(c, '下一页|Next|下一頁|ถัดไป')),
                  ),
                ],
              ),
          ],
        );
      },
    ),
  );
}

class PartyAllocationDetailPage extends StatefulWidget {
  const PartyAllocationDetailPage({
    super.key,
    required this.storeRef,
    required this.partyRef,
    this.call = callPartyAllocation,
    this.openActivity = openInvitedTogetherActivity,
  });
  final String storeRef, partyRef;
  final PartyAllocationCall call;
  final Future<void> Function(BuildContext, String) openActivity;
  @override
  State<PartyAllocationDetailPage> createState() => _AllocationDetailState();
}

class _AllocationDetailState extends State<PartyAllocationDetailPage> {
  late Future<Map<String, dynamic>> _future = _load();
  Future<Map<String, dynamic>> _load() => widget.call({
    'action': 'detail',
    'storeRef': widget.storeRef,
    'partyRef': widget.partyRef,
  });
  final Set<String> _selected = {};
  final Map<String, String> _requests = {};
  String? _table, _error;
  bool _assigning = false, _cancelling = false;
  bool get _busy => _assigning || _cancelling;

  void _reload() {
    setState(() {
      _error = null;
      _future = _load();
    });
  }

  Future<void> _openActivity() async {
    await widget.openActivity(context, widget.partyRef);
    if (mounted) _reload();
  }

  Future<void> _cancelParty(
    Map<String, dynamic> party, {
    bool paid = false,
  }) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: Text(
          reservationText(
            c,
            '确认取消活动？|Cancel this activity?|確認取消活動？|ยืนยันยกเลิกกิจกรรมนี้หรือไม่',
          ),
        ),
        content: Text(
          [
            '${party['theme']}\n${reservationDate(party['startsAt'])} – ${reservationDate(party['endsAt'])}',
            reservationText(
              c,
              '取消后将关闭本场待付款的报名订单，释放全部预留桌位。|This will close all unpaid bookings for this session and release all reserved tables.|取消後將關閉本場待付款的報名訂單，釋放全部預留桌位。|การยกเลิกจะปิดรายการจองรอบนี้ที่ยังไม่ได้ชำระเงินและคืนโต๊ะที่จองไว้ทั้งหมดให้ว่าง',
            ),
            if (paid)
              reservationText(
                c,
                '已确认报名的入场券将失效。参加者实付全额原路退回，退还已抵扣的优惠券和金币，商家无需额外赔付。退款到账时间以支付渠道为准。|Confirmed tickets will be void. Guests will receive full refunds to the original payment method and get their coupons and coins back. No extra compensation is due. Refund timing depends on the payment provider.|已確認報名的入場券將失效。參加者實付全額原路退回，退還已抵扣的優惠券和金幣，商家無需額外賠付。退款到帳時間以支付渠道為準。|บัตรที่ยืนยันแล้วจะใช้ไม่ได้ ผู้เข้าร่วมจะได้รับเงินคืนเต็มจำนวนผ่านช่องทางเดิม พร้อมคูปองและเหรียญที่ใช้ไป ร้านค้าไม่ต้องจ่ายค่าชดเชยเพิ่มเติม ระยะเวลาคืนเงินขึ้นอยู่กับผู้ให้บริการชำระเงิน',
              ),
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(
              reservationText(c, '保留活动|Keep activity|保留活動|จัดกิจกรรมต่อ'),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: Text(
              reservationText(c, '确认取消|Confirm cancellation|確認取消|ยืนยันยกเลิก'),
            ),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() {
      _cancelling = true;
      _error = null;
    });
    try {
      final receipt = await widget.call({
        'action': paid ? 'cancelPaidParty' : 'cancelParty',
        'storeRef': widget.storeRef,
        'partyRef': widget.partyRef,
      });
      if (receipt['storeRef'] != widget.storeRef ||
          receipt['partyRef'] != widget.partyRef ||
          !reservationFlag(receipt['cancelled'])) {
        throw StateError('未取得本场取消回执');
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cancelling = false;
        _error = e is AuthFailure && e.code.startsWith('PARTY_ALLOCATION_')
            ? e.message
            : reservationText(
                context,
                '取消结果尚未确认，请重试以核对本场状态。|Cancellation is unconfirmed. Retry to check this session.|取消結果尚未確認，請重試以核對本場狀態。|ยังไม่ยืนยันผลการยกเลิก โปรดลองอีกครั้งเพื่อตรวจสอบรอบนี้',
              );
      });
    }
  }

  String _tableOccupancy(BuildContext c, Map<String, dynamic> table) =>
      '${table['assignedCount']} / ${table['capacity']} ${reservationText(c, '人|guests|人|คน')}';

  String _guestSeat(BuildContext c, Map<String, dynamic> member) {
    final table =
        member['tableName'] ??
        reservationText(c, '待分座|Unassigned|待分座|ยังไม่จัดที่นั่ง');
    return reservationFlag(member['admitted'])
        ? '$table · ${reservationText(c, '已入场|Admitted|已入場|เข้างานแล้ว')}'
        : '$table';
  }

  Future<void> _roster(List<Map<String, dynamic>> members, String title) async {
    String query = '';
    int filter = 0;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (c) => StatefulBuilder(
          builder: (c, update) {
            String t(String s) => reservationText(c, s);
            final groups = [
              t('全部|All|全部|ทั้งหมด'),
              t('待分座|Unassigned|待分座|ยังไม่จัดที่นั่ง'),
              t('待入场|Expected|待入場|รอเข้างาน'),
              t('已入场|Admitted|已入場|เข้างานแล้ว'),
            ];
            final visible = members.where((m) {
              final admitted = reservationFlag(m['admitted']);
              return (filter == 0 ||
                      filter == 1 && m['tableName'] == null ||
                      filter == 2 && !admitted ||
                      filter == 3 && admitted) &&
                  "${m['nickname']} ${m['tableName'] ?? ''}"
                      .toLowerCase()
                      .contains(query);
            }).toList();
            return reservationScaffold(
              c,
              title: t('报名名单|Guest list|報名名單|รายชื่อ'),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    onChanged: (v) =>
                        update(() => query = v.trim().toLowerCase()),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xff202020),
                      prefixIcon: const Icon(Icons.search),
                      hintText: t('搜索昵称或卡座|Name or table|搜尋暱稱或卡座|ชื่อหรือโต๊ะ'),
                      border: OutlineInputBorder(
                        borderSide: BorderSide.none,
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final (i, label) in groups.indexed)
                        ChoiceChip(
                          label: Text(label),
                          showCheckmark: false,
                          selected: filter == i,
                          onSelected: (_) => update(() => filter = i),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (visible.isEmpty)
                    Center(
                      child: Text(t('暂无匹配的顾客|No matches|暫無匹配的顧客|ไม่พบลูกค้า')),
                    ),
                  for (final m in visible)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xff38322c),
                        child: Icon(
                          Icons.person_outline,
                          color: reservationGold,
                        ),
                      ),
                      title: Text('${m['nickname']}'),
                      subtitle: Text(_guestSeat(c, m)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        final table = m['tableRef'];
                        final others = members.where(
                          (v) =>
                              v != m && table != null && v['tableRef'] == table,
                        );
                        showModalBottomSheet<void>(
                          context: c,
                          isScrollControlled: true,
                          useSafeArea: true,
                          backgroundColor: const Color(0xff202020),
                          builder: (sheet) => SafeArea(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(22),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    '${m['nickname']}',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  reservationRow(
                                    t('报名详情|Registration|報名詳情|การลงทะเบียน'),
                                    title,
                                  ),
                                  reservationRow(
                                    t('卡座|Table|卡座|โต๊ะ'),
                                    _guestSeat(c, m),
                                  ),
                                  reservationRow(
                                    t('到店核销|Check-in|到店核銷|เช็คอิน'),
                                    reservationFlag(m['admitted'])
                                        ? groups[3]
                                        : groups[2],
                                  ),
                                  if (others.isNotEmpty) ...[
                                    const Divider(),
                                    Text(
                                      t(
                                        '同桌成员|Table guests|同桌成員|เพื่อนร่วมโต๊ะ',
                                      ),
                                    ),
                                    for (final other in others)
                                      ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: Text('${other['nickname']}'),
                                        trailing: Text(
                                          reservationFlag(other['admitted'])
                                              ? groups[3]
                                              : groups[2],
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _assign() async {
    if (_busy || _table == null || _selected.isEmpty) return;
    final bookings = _selected.toList()..sort();
    final key = jsonEncode([_table, bookings]);
    setState(() {
      _assigning = true;
      _error = null;
    });
    try {
      final result = await widget.call({
        'action': 'assign',
        'storeRef': widget.storeRef,
        'partyRef': widget.partyRef,
        'tableRef': _table,
        'bookingRefs': bookings,
        'requestId': _requests.putIfAbsent(key, () => const Uuid().v4()),
      });
      if (result['operation'] == null) throw StateError('未取得分座回执');
      if (mounted) {
        setState(() {
          _future = Future.value(result);
          _selected.clear();
          _requests.remove(key);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              reservationText(
                context,
                '位置安排成功|Seats assigned|位置安排成功|จัดที่นั่งสำเร็จ',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _assigning = false);
    }
  }

  @override
  Widget build(BuildContext c) => FutureBuilder<Map<String, dynamic>>(
    future: _future,
    builder: (c, s) {
      final data = s.data,
          party = data?['party'] as Map<String, dynamic>?,
          tables = reservationRows(data?['tables']),
          members = reservationRows(data?['members']);
      final canCancel =
          reservationFlag(party?['canCancelParty']) &&
          party?['ref'] == widget.partyRef;
      final canCancelPaid =
          reservationFlag(party?['canCancelPaidParty']) &&
          party?['ref'] == widget.partyRef;
      final hours = party?['autoSeatHours'] as int?;
      final autoTime = hours == null
          ? null
          : togetherAutoSeatTime(
              DateTime.parse(party!['startsAt'] as String),
              hours,
            );
      final canAssign =
          !canCancel && hours == null && reservationFlag(party?['canAssign']);
      final enabled = canAssign && !_busy;
      return reservationScaffold(
        c,
        title: reservationText(
          c,
          '活动分座|Activity seating|活動分座|จัดที่นั่งกิจกรรม',
        ),
        actions: [
          if (party != null && !_busy && !s.hasError)
            PartyReceivablesAction(
              storeRef: widget.storeRef,
              call: widget.call,
              party: party,
            ),
        ],
        bottom: data == null || s.hasError
            ? null
            : canCancel
            ? reservationButton(
                reservationText(
                  c,
                  _busy
                      ? '正在取消…|Cancelling…|正在取消…|กำลังยกเลิก…'
                      : '取消活动|Cancel activity|取消活動|ยกเลิกกิจกรรม',
                ),
                _busy ? null : () => _cancelParty(party!),
                outline: true,
              )
            : !canAssign
            ? reservationButton(
                reservationText(
                  c,
                  '查看活动详情|Activity details|查看活動詳情|ดูรายละเอียดกิจกรรม',
                ),
                _busy ? null : _openActivity,
              )
            : reservationButton(
                _assigning
                    ? reservationText(c, '正在确认…|Confirming…|正在確認…|กำลังยืนยัน…')
                    : reservationText(
                        c,
                        '确认安排|Confirm assignment|確認安排|ยืนยันที่นั่ง',
                      ),
                enabled && _table != null && _selected.isNotEmpty
                    ? _assign
                    : null,
              ),
        body: s.hasError
            ? Center(
                child: TextButton(
                  onPressed: _reload,
                  child: Text(reservationText(c, '重试|Retry|重試|ลองอีกครั้ง')),
                ),
              )
            : data == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    '${party?['theme']}',
                    style: const TextStyle(fontSize: 22, color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  if (canCancel || canCancelPaid)
                    Text(
                      '${reservationDate(party?['startsAt'])} – ${reservationDate(party?['endsAt'])}',
                      style: const TextStyle(color: Colors.white60),
                    ),
                  if (canCancelPaid) ...[
                    const SizedBox(height: 12),
                    reservationButton(
                      reservationText(
                        c,
                        _cancelling ? '正在取消…|Cancelling…|正在取消…|กำลังยกเลิก…' : '取消活动并退款|Cancel and refund|取消活動並退款|ยกเลิกและคืนเงิน',
                      ),
                      _busy ? null : () => _cancelParty(party!, paid: true),
                      outline: true,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _reload,
                      child: Text(
                        reservationText(
                          c,
                          '刷新活动|Refresh activity|重新整理活動|รีเฟรชกิจกรรม',
                        ),
                      ),
                    ),
                  ],
                  if (autoTime != null)
                    Text(
                      reservationText(
                        c,
                        '预计 $autoTime（北京时间）自动分桌，之后报名自动补位。|Automatic seating is scheduled for $autoTime Beijing time. Later bookings fill open seats automatically.|預計 $autoTime（北京時間）自動分桌，之後報名自動補位。|จัดโต๊ะอัตโนมัติประมาณ $autoTime น. เวลาปักกิ่ง การจองภายหลังจะเติมที่ว่างอัตโนมัติ',
                      ),
                      style: const TextStyle(
                        color: reservationGold,
                        height: 1.5,
                      ),
                    ),
                  if (!canCancel)
                    Text(
                      reservationText(
                        c,
                        canAssign
                            ? '选择已付款顾客，再选择预留位置。已核销的顾客不能调桌。|Select paid guests and a reserved table. Admitted guests cannot move.|選擇已付款顧客，再選擇預留位置。已核銷的顧客不能調桌。|เลือกแขกที่ชำระแล้วและโต๊ะที่จองไว้ แขกที่เข้างานแล้วย้ายไม่ได้'
                            : '本场不支持手动分座。如有调座申请，可在活动详情中审核。已核销的顾客不能调桌。|Manual seating is unavailable. Review seat changes in activity details. Admitted guests cannot move.|本場不支援手動分座。如有調座申請，可在活動詳情中審核。已核銷的顧客不能調桌。|กิจกรรมนี้ไม่รองรับการจัดที่นั่งเอง ตรวจสอบคำขอย้ายที่นั่งในรายละเอียดกิจกรรม แขกที่เข้างานแล้วย้ายไม่ได้',
                      ),
                      style: const TextStyle(
                        color: Colors.white60,
                        height: 1.5,
                      ),
                    ),
                  const SizedBox(height: 20),
                  reservationPanel(
                    RadioGroup<String>(
                      groupValue: _table,
                      onChanged: (v) {
                        if (enabled) setState(() => _table = v);
                      },
                      child: Column(
                        children: [
                          for (final t in tables)
                            if (!canAssign)
                              reservationRow(
                                '${t['name']}',
                                _tableOccupancy(c, t),
                              )
                            else
                              RadioListTile<String>(
                                value: '${t['ref']}',
                                enabled:
                                    enabled && reservationFlag(t['active']),
                                activeColor: const Color(0xffcebea4),
                                title: Text('${t['name']}'),
                                subtitle: Text(_tableOccupancy(c, t)),
                              ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (members.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        reservationText(c, '报名名单|Guest list|報名名單|รายชื่อ'),
                      ),
                      subtitle: Text(
                        "${reservationText(c, '已入场|Admitted|已入場|เข้างานแล้ว')} ${members.where((m) => reservationFlag(m['admitted'])).length} / ${members.length}",
                      ),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: reservationGold,
                      ),
                      onTap: () => _roster(members, "${party?['theme']}"),
                    ),
                  if (members.isEmpty)
                    Text(
                      reservationText(
                        c,
                        '暂无已付款顾客|No paid guests yet|暫無已付款顧客|ยังไม่มีแขกที่ชำระเงิน',
                      ),
                    ),
                  if (members.isNotEmpty)
                    reservationPanel(
                      Column(
                        children: [
                          for (final m in members)
                            if (!canAssign)
                              reservationRow(
                                '${m['nickname']}',
                                _guestSeat(c, m),
                              )
                            else
                              CheckboxListTile(
                                key: ValueKey('guest-${m['bookingRef']}'),
                                value: _selected.contains(m['bookingRef']),
                                activeColor: const Color(0xffcebea4),
                                onChanged:
                                    enabled && !reservationFlag(m['admitted'])
                                    ? (checked) => setState(() {
                                        if (checked == true &&
                                            _selected.length < 100) {
                                          _selected.add('${m['bookingRef']}');
                                        }
                                        if (checked != true) {
                                          _selected.remove(m['bookingRef']);
                                        }
                                      })
                                    : null,
                                title: Text('${m['nickname']}'),
                                subtitle: Text(_guestSeat(c, m)),
                              ),
                        ],
                      ),
                    ),
                ],
              ),
      );
    },
  );
}
