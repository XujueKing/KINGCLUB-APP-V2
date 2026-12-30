import 'package:flutter/material.dart';

import '../../../core/formatters/money.dart';
import '../data/together_play.dart';
import 'reservation_components.dart' show reservationDate, reservationText;

class TogetherReceiptDetails extends StatelessWidget {
  const TogetherReceiptDetails({
    super.key,
    required this.party,
    required this.receipt,
    this.showOrderInfo = true,
  });

  final TogetherParty party;
  final TogetherMemberReceipt receipt;
  final bool showOrderInfo;

  @override
  Widget build(BuildContext context) {
    String text(String labels) => reservationText(context, labels);
    String money(int amount) => '¥${moneyCents(amount)}';

    final method = text(switch (receipt.method) {
      'platform_cash' => 'APP 余额|App balance|APP 餘額|ยอดเงินในแอป',
      'store_balance' => '本店储值|Store balance|本店儲值|ยอดเงินในร้าน',
      'wechat' => '微信支付|WeChat Pay|微信支付|WeChat Pay',
      _ => '免付报名|No payment due|免付報名|สมัครโดยไม่ต้องชำระเงิน',
    });
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$method · ${reservationDate(receipt.paidAt)}'),
          if (receipt.couponDiscountMinor > 0)
            Text(
              '${receipt.couponName ?? text('优惠券|Coupon|優惠券|คูปอง')} '
              '${text('抵扣|discount|抵扣|ส่วนลด')} ${money(receipt.couponDiscountMinor)}',
            ),
          if (receipt.coins > 0)
            Text(
              '${receipt.coins} ${text('金币抵扣|coins applied|金幣抵扣|เหรียญที่ใช้ลดราคา')} ${money(receipt.coinDiscountMinor)}',
            ),
          if (receipt.refundStatus == 'refunded') ...[
            if ((receipt.refundMinor ?? 0) > 0)
              Text(
                '${text('原路退回|Refund to original method|原路退回|คืนเงินตามช่องทางเดิม')} ${money(receipt.refundMinor!)}',
              ),
            if ((receipt.returnedCoins ?? 0) > 0)
              Text(
                '${text('退回|Returned|退回|คืน')} ${receipt.returnedCoins} ${text('金币|coins|金幣|เหรียญ')}',
              ),
            if (receipt.couponRestored)
              Text(
                text(
                  '原券已退回，有效期不变|Coupon restored with its original expiry date|原券已退回，有效期不變|คืนคูปองแล้ว วันหมดอายุคงเดิม',
                ),
              ),
            if ((receipt.compensationMinor ?? 0) > 0)
              Text(
                '${text('另获补偿|Extra compensation|另獲補償|เงินชดเชยเพิ่มเติม')} ${money(receipt.compensationMinor!)}',
              ),
          ],
          if (receipt.refundStatus == 'review')
            Text(
              text(
                '请保留单号，联系平台客服核对退款进度|Keep your reference and contact support to check the refund.|請保留單號，聯絡平台客服核對退款進度|โปรดเก็บเลขที่รายการและติดต่อฝ่ายบริการเพื่อตรวจสอบการคืนเงิน',
              ),
            ),
          if (showOrderInfo) ...[
            const SizedBox(height: 6),
            if (party.place.isNotEmpty) Text(party.place),
            if ((party.bookingRef ?? party.ticketNumber) case final ref?)
              SelectableText('${text('订单号|Order ID|訂單號|เลขคำสั่งซื้อ')} $ref'),
          ],
          if (receipt.refundRef case final ref?)
            SelectableText(
              '${text('退款单号|Refund ID|退款單號|เลขที่การคืนเงิน')} $ref',
            ),
        ],
      ),
    );
  }
}
