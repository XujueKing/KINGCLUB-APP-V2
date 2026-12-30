import 'package:flutter/material.dart';

import '../../auth/domain/auth_repository.dart';
import '../data/party_allocation.dart';
import '../data/reservation_products.dart';
import '../data/together_party_draft.dart';
import 'reservation_components.dart';

typedef _Row = Map<String, dynamic>;

String _title(BuildContext c) =>
    reservationText(c, '活动对账|Event accounts|活動對帳|บัญชีกิจกรรม');

class PartyReceivablesAction extends StatelessWidget {
  const PartyReceivablesAction({
    super.key,
    required this.storeRef,
    required this.call,
    this.party,
  });

  final String storeRef;
  final PartyAllocationCall call;
  final Map<String, dynamic>? party;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            PartyReceivablesPage(storeRef: storeRef, call: call, party: party),
      ),
    ),
    style: TextButton.styleFrom(foregroundColor: reservationGold),
    child: Text(
      party == null
          ? reservationText(context, '活动对账|Accounts|活動對帳|บัญชี')
          : reservationText(context, '本场对账|Accounts|本場對帳|บัญชี'),
    ),
  );
}

class PartyReceivablesPage extends StatefulWidget {
  const PartyReceivablesPage({
    super.key,
    required this.storeRef,
    this.party,
    this.call = callPartyAllocation,
  });

  final String storeRef;
  final Map<String, dynamic>? party;
  final PartyAllocationCall call;

  @override
  State<PartyReceivablesPage> createState() => _PartyReceivablesPageState();
}

class _PartyReceivablesPageState extends State<PartyReceivablesPage> {
  int _page = 0;
  late Future<_Row> _future = _load();

  String _text(String labels) => reservationText(context, labels);

  Future<_Row> _load() async {
    final ref = widget.party?['ref'];
    final result = await widget.call({
      'action': ref == null ? 'receivableParties' : 'receivables',
      'storeRef': widget.storeRef,
      'partyRef': ?ref,
      'page': _page,
    });
    if (result['page'] != _page || result['partyRef'] != ref) {
      throw const FormatException('Activity ledger scope mismatch');
    }
    return result;
  }

  void _openPage(int page) => setState(() {
    _page = page;
    _future = _load();
  });

  @override
  Widget build(BuildContext context) {
    final party = widget.party;
    return FutureBuilder<_Row>(
      future: _future,
      builder: (c, snapshot) {
        final completed = snapshot.connectionState == ConnectionState.done;
        final data = completed ? snapshot.data : null;
        final items = reservationRows(data?['items']);
        final hasMore = reservationFlag(data?['hasMore']);
        return reservationScaffold(
          c,
          title: _title(c),
          actions: [
            IconButton(
              tooltip: _text('刷新|Refresh|重新整理|รีเฟรช'),
              icon: const Icon(Icons.refresh_rounded),
              onPressed: completed ? () => _openPage(0) : null,
            ),
          ],
          bottom: data != null && (_page > 0 || hasMore)
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: _page > 0 ? () => _openPage(_page - 1) : null,
                      child: Text(_text('上一页|Previous|上一頁|ก่อนหน้า')),
                    ),
                    Text('${_page + 1}'),
                    TextButton(
                      onPressed: hasMore ? () => _openPage(_page + 1) : null,
                      child: Text(_text('下一页|Next|下一頁|ถัดไป')),
                    ),
                  ],
                )
              : null,
          body: !completed
              ? const Center(child: CircularProgressIndicator())
              : data == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          snapshot.error is AuthFailure
                              ? (snapshot.error as AuthFailure).message
                              : _text(
                                  '未能获取对账数据|Could not load event accounts|未能取得對帳資料|โหลดข้อมูลบัญชีไม่สำเร็จ',
                                ),
                        ),
                        TextButton(
                          onPressed: () => _openPage(_page),
                          child: Text(_text('重试|Retry|重試|ลองอีกครั้ง')),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  key: ValueKey(_page),
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (party == null)
                      for (final row in items) _event(row)
                    else ...[
                      _summary(party, data['summary'] as _Row),
                      Text(
                        _text('订单明细|Orders|訂單明細|รายละเอียดรายการ'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final row in items) _order(row),
                    ],
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Text(
                          _text(
                            party == null
                                ? '暂无可对账的场次|No events to review|暫無可對帳的場次|ยังไม่มีกิจกรรมให้ตรวจสอบ'
                                : '本场暂无收款记录|No payments for this event|本場暫無收款紀錄|ยังไม่มีรายการชำระเงินในรอบนี้',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white60),
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }

  String _time(String value) =>
      TogetherPartySchedule.beijingTime(DateTime.parse(value));

  Widget _event(_Row event) => reservationPanel(
    ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        event['theme'] as String,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
      ),
      subtitle: Text(
        '${_time(event['startsAt'])} · ${_text(switch (event['status']) {
          'cancelled' => '已取消|Cancelled|已取消|ยกเลิกแล้ว',
          'ended' => '已结束|Ended|已結束|สิ้นสุดแล้ว',
          'scheduled' => '已排期|Scheduled|已排期|กำหนดแล้ว',
          _ => '已发布|Published|已發布|เผยแพร่แล้ว',
        })}',
      ),
      trailing: const Icon(Icons.chevron_right, color: reservationGold),
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PartyReceivablesPage(
            storeRef: widget.storeRef,
            party: event,
            call: widget.call,
          ),
        ),
      ),
    ),
  );

  Widget _summary(_Row event, _Row summary) => reservationPanel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        reservationSummaryHeader(
          store: event['theme'] as String,
          subtitle:
              '${_time(event['startsAt'])} · ${_text('北京时间|Beijing time|北京時間|เวลาเป่ยจิง')}',
        ),
        const SizedBox(height: 8),
        Text(
          _text('门店待结算|Pending settlement|門市待結算|ยอดรอโอนให้ร้าน'),
          style: const TextStyle(color: Colors.white70),
        ),
        Text(
          '¥${reservationMoney(summary['pendingCents'])}',
          style: const TextStyle(
            color: reservationGold,
            fontSize: 28,
            fontWeight: FontWeight.w600,
          ),
        ),
        reservationRow(
          _text('订单 / 已核销|Orders / admitted|訂單 / 已核銷|รายการ / เข้างานแล้ว'),
          '${summary['orderCount']} / ${summary['admittedCount']}',
        ),
        reservationRow(
          _text('待结 / 已结单数|Pending / settled orders|待結 / 已結筆數|รอโอน / โอนแล้ว'),
          '${summary['pendingCount']} / ${summary['settledCount']}',
        ),
        reservationRow(
          _text(
            '已退 / 处理中 / 复核|Refunded / processing / review|已退 / 處理中 / 複核|คืนแล้ว / กำลังคืน / รอตรวจ',
          ),
          '${summary['refundedCount']} / ${summary['processingCount']} / ${summary['reviewCount']}',
        ),
        _amount(
          summary,
          'expectedRefundCents',
          '原路应退|Refunds due|原路應退|ยอดที่ต้องคืน',
        ),
        _amount(summary, 'refundCents', '已原路退回|Refunded|已原路退回|คืนเงินแล้ว'),
        const Divider(color: Colors.white12),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: Text(
            _text(
              '本场收款与冲正|Payments and reversals|本場收款與沖正|ยอดรับและการกลับรายการ',
            ),
          ),
          children: [
            _amount(
              summary,
              'platformCashCents',
              'APP 余额|App balance|APP 餘額|ยอดเงินแอป',
            ),
            _amount(summary, 'wechatCents', '微信支付|WeChat Pay|微信支付|WeChat Pay'),
            _amount(
              summary,
              'storeBalanceCents',
              '本店储值|Store credit|本店儲值|เงินฝากร้าน',
            ),
            ..._adjustments(summary),
            Text(
              _text(
                '本店储值不重复结算。佣金单列，未从门店待结算金额中扣除。|Store credit is not paid twice. Commission is shown separately from pending settlement.|本店儲值不重複結算。佣金單列，未從門市待結算金額中扣除。|เงินฝากร้านไม่ถูกโอนซ้ำ ค่าคอมมิชชันแสดงแยกจากยอดรอโอน',
              ),
              style: const TextStyle(color: Colors.white60, height: 1.4),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _amount(_Row data, String field, String label) =>
      reservationRow(_text(label), '¥${reservationMoney(data[field])}');

  List<Widget> _adjustments(_Row row) => [
    for (final line in const {
      'couponCents': '商家券抵扣|Venue coupons|商家券抵扣|คูปองร้าน',
      'subsidyCents': '金币补贴|Coin subsidy|金幣補貼|เงินชดเชยเหรียญ',
      'reversedPendingCents':
          '已冲回待结算|Pending reversed|已沖回待結算|ยอดรอโอนที่กลับรายการ',
      'compensationCents':
          '移除赔付门店|Removal compensation to venue|移除賠付門市|ชดเชยร้านจากการนำออก',
      'participantCompensationCents': '移除赔付参加者|Removal compensation to guest|移除賠付參加者|ชดเชยผู้ร่วมงานจากการนำออก',
      'restoredStoreCents': '移除补回储值（已计入待结）|Restored credit included in pending|移除補回儲值（已計入待結）|เงินฝากที่คืนเข้ายอดรอโอนแล้ว',
      'merchantFeeCents': '原应付平台佣金|Original platform commission|原應付平台佣金|ค่าคอมมิชชันแพลตฟอร์มเดิม',
      'reversedFeeCents':
          '已冲正佣金|Commission reversed|已沖正佣金|ค่าคอมมิชชันที่กลับรายการ',
    }.entries)
      if (row[line.key] != '0') _amount(row, line.key, line.value),
  ];

  Widget _order(_Row order) {
    final n = order['number'];
    final method = _text(switch (order['method']) {
      'wechat' => '微信支付|WeChat Pay|微信支付|WeChat Pay',
      'platform_cash' => 'APP 余额|App balance|APP 餘額|ยอดเงินแอป',
      'store_balance' => '本店储值|Store credit|本店儲值|เงินฝากร้าน',
      'free' => '零元|Zero due|零元|ไม่มีค่าใช้จ่าย',
      _ => '待核对|Check payment|待核對|รอตรวจ',
    });
    final status = _text(switch (order['refundStatus']) {
      'processing' => '退款处理中|Refund processing|退款處理中|กำลังคืนเงิน',
      'review' => '退款待复核|Review refund|退款待複核|ตรวจสอบการคืนเงิน',
      'refunded' => '已退款|Refunded|已退款|คืนเงินแล้ว',
      _ =>
        reservationFlag(order['admitted'])
            ? '已核销|Admitted|已核銷|เข้างานแล้ว'
            : '未核销|Not admitted|未核銷|ยังไม่เข้างาน',
    });
    return reservationPanel(
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        title: Text(
          '${_text('第 $n 笔|Order $n|第 $n 筆|รายการที่ $n')} · $method',
        ),
        subtitle: Text(
          '${_time(order['paidAt'])}\n¥${reservationMoney(order['paidCents'])}  ·  $status',
          style: const TextStyle(color: Colors.white70, height: 1.5),
        ),
        children: [
          reservationRow(
            _text('结算状态|Settlement|結算狀態|การชำระบัญชี'),
            _text(switch (order['settlementStatus']) {
              'pending' => '待结算|Pending|待結算|รอโอน',
              'settled' => '已结算|Settled|已結算|โอนแล้ว',
              _ => '无需结算|Not due|無需結算|ไม่มียอดโอน',
            }),
          ),
          _amount(
            order,
            'paidCents',
            '原渠道实付|Channel payment|原管道實付|ยอดชำระจริง',
          ),
          _amount(order, 'pendingCents', '待结算|Pending amount|待結算|ยอดรอโอน'),
          if (order['refundStatus'] != null) ...[
            _amount(
              order,
              'expectedRefundCents',
              '原路应退|Refund due|原路應退|ยอดที่ต้องคืน',
            ),
            _amount(order, 'refundCents', '已原路退回|Refunded|已原路退回|คืนเงินแล้ว'),
          ],
          ..._adjustments(order),
        ],
      ),
    );
  }
}
