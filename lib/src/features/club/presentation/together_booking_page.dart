import 'package:kingclub/src/core/formatters/money.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fluwx/fluwx.dart' show FluwxCancelable;

import '../../commerce/data/ios_wechat_payment.dart';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../auth/domain/auth_repository.dart';
import '../../../core/design_system/king_checkout.dart';
import '../../../core/design_system/king_components.dart';
import '../data/secure_together_play_repository.dart';
import '../data/together_play.dart';
import 'reservation_components.dart';
import 'together_play_page.dart' show togetherTimeRange;
import 'together_ticket_page.dart';
import 'together_seat_picker.dart';

class TogetherBookingPage extends StatefulWidget {
  const TogetherBookingPage({
    super.key,
    required this.party,
    required this.repository,
  });
  final TogetherParty party;
  final SecureTogetherPlayRepository repository;
  @override
  State<TogetherBookingPage> createState() => _TogetherBookingPageState();
}

class _TogetherBookingPageState extends State<TogetherBookingPage>
    with WidgetsBindingObserver {
  static const _wechat = MethodChannel('kingclub/wechat-payment');
  Timer? _poll;
  FluwxCancelable? _wechatReturn;
  bool _foreground = true;
  bool get _wechatAvailable =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          (defaultTargetPlatform == TargetPlatform.iOS &&
              IosWechatPayment.enabled));
  final requestRef = const Uuid().v4();
  TogetherBooking? booking;
  TogetherSeatChoice? seatChoice;
  bool get _offersSeatChoice =>
      !widget.party.weeklyFriday && widget.party.tables.isNotEmpty;
  bool busy = false;
  String? error;
  String method = 'store_balance';
  final coinsInput = TextEditingController(text: '0');
  bool uncertain = false;
  bool get _needsPaymentCheck => uncertain || booking?.status == 'paying';
  int? sentCoins;
  String? sentMethod;
  List<TogetherCoupon> coupons = [];
  TogetherCoupon? coupon, sentCoupon;

  @override
  void dispose() {
    _poll?.cancel();
    _wechatReturn?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    coinsInput.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    final b = booking;
    if (busy || uncertain || b == null || b.status != 'pending') return;
    final coins = int.tryParse(coinsInput.text);
    final selectedCoupon = coupon;
    final afterCoupon = b.payableMinor - (selectedCoupon?.discountMinor ?? 0);
    if (coins == null || coins < 0 || coins * 10 > afterCoupon) {
      setState(() => error = '请填写有效金币数，10金币抵1元');
      return;
    }
    final selected = afterCoupon == coins * 10 ? 'free' : method;
    sentCoupon = selectedCoupon;
    sentCoins = coins;
    sentMethod = selected;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (selected == 'wechat') {
        if (defaultTargetPlatform == TargetPlatform.iOS &&
            !await IosWechatPayment.prepare()) {
          if (mounted) setState(() => error = '请先安装微信，再继续付款');
          return;
        }
        final result = await widget.repository.wechatBooking(
          b,
          action: 'prepare',
          storeRef: widget.party.storeRef,
          coins: coins,
          coupon: selectedCoupon,
        );
        if (!mounted) return;
        _applyPayment(result);
        if (result.payment != null) {
          final launched = defaultTargetPlatform == TargetPlatform.iOS
              ? await IosWechatPayment.pay(result.payment!)
              : await _wechat.invokeMethod<bool>('pay', result.payment);
          if (mounted) {
            setState(
              () => error = launched == true
                  ? '请在微信确认付款，返回后自动核对结果'
                  : '未能打开微信，请查询或取消原付款后重试',
            );
          }
        }
        return;
      }
      final paid = await widget.repository.payBooking(
        b,
        method: selected,
        coins: coins,
        coupon: selectedCoupon,
        storeRef: widget.party.storeRef,
      );
      if (mounted) {
        setState(() {
          booking = paid;
          uncertain = false;
        });
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          uncertain =
              !(e is AuthFailure &&
                  const {
                    'TOGETHER_COUPON_UNAVAILABLE',
                    'TOGETHER_COINS_NOT_ALLOWED',
                    'TOGETHER_COINS_EXCESS',
                    'TOGETHER_BALANCE_INSUFFICIENT',
                    'MEMBER_ASSETS_INSUFFICIENT',
                    'MEMBER_ASSETS_CHANGED',
                    'MEMBER_ASSETS_UNAVAILABLE',
                    'MEMBER_ASSETS_RANGE',
                    'PLATFORM_CASH_STORE_NOT_AUTHORIZED',
                    'STORE_BALANCE_DEBIT_UNAVAILABLE',
                    'STORE_BALANCE_RULES_UNAVAILABLE',
                    'TOGETHER_NOT_ELIGIBLE',
                    'TOGETHER_PRICE_CHANGED',
                    'TOGETHER_FULL',
                    'TOGETHER_GENDER_FULL',
                    'TOGETHER_NOT_PAYABLE',
                    'TOGETHER_PAYMENT_METHOD',
                    'WECHAT_NOT_READY',
                    'WECHAT_APP_MAPPING_REQUIRED',
                    'ACTIVITY_SEAT_TAKEN',
                    'ACTIVITY_SEAT_TABLES_PENDING',
                    'ACTIVITY_SEAT_RECONCILE_REQUIRED',
                    'ACTIVITY_SEAT_UNAVAILABLE',
                    'ACTIVITY_SEAT_GENDER_REQUIRED',
                    'ACTIVITY_SEAT_STATE',
                  }.contains(e.code));
          error = e is AuthFailure ? e.message : '未能确认付款结果';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        IosWechatPayment.enabled) {
      _wechatReturn = IosWechatPayment.onReturn(() => _checkPayment());
    }
    _poll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted &&
          _foreground &&
          _needsPaymentCheck &&
          ModalRoute.of(context)?.isCurrent == true) {
        _checkPayment();
      }
    });
    final party = widget.party;
    if (party.bookingStatus == 'paying' &&
        party.bookingRef != null &&
        party.bookingPayableMinor != null) {
      // Verify the original payment even after sales close.
      booking = TogetherBooking(
        ref: party.bookingRef!,
        partyRef: party.ref,
        status: 'paying',
        basePriceMinor: party.bookingPayableMinor!,
        ageSurchargeMinor: 0,
        payableMinor: party.bookingPayableMinor!,
      );
      _checkPayment();
    } else if (_offersSeatChoice) {
      // The picker pushes a route, which cannot happen during initState.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _prepare();
      });
    } else {
      _prepare();
    }
  }

  Future<void> _prepare() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (_offersSeatChoice && seatChoice == null) {
        final value = await showTogetherSeatPicker(context, widget.party);
        if (!mounted) return;
        if (value == null) {
          Navigator.pop(context);
          return;
        }
        seatChoice = value;
      }
      final result = await widget.repository.prepareBooking(
        widget.party.ref,
        requestRef: requestRef,
        seatChoice: seatChoice,
      );
      if (widget.party.bookingRef != null &&
          result.ref != widget.party.bookingRef) {
        throw const AuthFailure('TOGETHER_BOOKING_CHANGED', '订单已变化，请返回刷新');
      }
      final available = result.status == 'pending'
          ? await widget.repository.coupons(result, widget.party.storeRef)
          : <TogetherCoupon>[];
      if (mounted) {
        setState(() {
          booking = result;
          if (result.status == 'paying') {
            uncertain = true;
            sentMethod = 'wechat';
          }
          coupons = available;
          coupon = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = e is AuthFailure ? e.message : '暂时无法确认报名，请重试');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _changeSeat() async {
    if (busy || uncertain || booking?.status != 'pending') return;
    setState(() => busy = true);
    try {
      final fresh = await widget.repository.detail(widget.party.ref);
      if (!mounted) return;
      final choice = await showTogetherSeatPicker(context, fresh);
      if (!mounted || choice == null) return;
      setState(() => seatChoice = choice);
    } catch (e) {
      if (mounted) {
        setState(() => error = e is AuthFailure ? e.message : '暂时无法读取座位');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (mounted) await _prepare();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && _needsPaymentCheck) _checkPayment();
  }

  void _applyPayment(TogetherWechatResult result) {
    if (!mounted || booking == null) return;
    final b = booking!;
    setState(() {
      booking = TogetherBooking(
        ref: b.ref,
        partyRef: b.partyRef,
        status: result.status,
        basePriceMinor: b.basePriceMinor,
        ageSurchargeMinor: b.ageSurchargeMinor,
        payableMinor: b.payableMinor,
      );
      uncertain = result.status == 'paying';
      if (result.status == 'pending' && sentMethod == 'wechat') {
        coupon = null;
        coinsInput.text = '0';
      }
      error = result.status == 'paying' ? '正在核对微信付款，请勿重复付款' : null;
    });
    if (result.status == 'paid') Navigator.pop(context);
  }

  Future<void> _checkPayment({bool cancel = false}) async {
    final b = booking;
    if (!mounted || busy || b == null || !_needsPaymentCheck) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.repository.wechatBooking(
        b,
        action: cancel ? 'cancel' : 'query',
        storeRef: widget.party.storeRef,
        expectedMethod: sentMethod ?? 'wechat',
        coins: sentCoins,
        coupon: sentCoupon,
      );
      if (!mounted) return;
      if (widget.party.bookingStatus == 'paying' &&
          result.status == 'pending') {
        // Return to the refreshed order before choosing a seat or paying again.
        Navigator.pop(context);
        return;
      }
      _applyPayment(result);
      if (result.status == 'pending' && sentMethod == 'wechat') {
        final available = await widget.repository.coupons(
          b,
          widget.party.storeRef,
        );
        if (mounted) setState(() => coupons = available);
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is AuthFailure ? e.message : '暂未确认付款结果，请继续查询原单',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String money(int amount) => '¥${moneyAmount((amount / 100))}';

  @override
  Widget build(BuildContext context) {
    final party = widget.party;
    final b = booking;
    final pending = b?.status == 'pending';
    final coins = int.tryParse(coinsInput.text) ?? 0;
    final amount = b == null
        ? 0
        : (b.payableMinor - (coupon?.discountMinor ?? 0) - coins * 10).clamp(
            0,
            b.payableMinor,
          );
    return Scaffold(
      backgroundColor: kingCheckoutBackground,
      appBar: kingAppBar(
        context: context,
        title: Text(party.weeklyFriday ? '确认付款' : '确认报名'),
        backgroundColor: kingCheckoutBackground,
        foregroundColor: Colors.white,
        leading: KingBackButton(onPressed: () => Navigator.pop(context)),
      ),
      bottomNavigationBar: pending
          ? KingCheckoutFooter(
              amountLabel: '抵扣后应付',
              amount: money(amount),
              action: uncertain
                  ? '核对原付款结果'
                  : b!.payableMinor == 0
                  ? '确认免费报名'
                  : '确认付款',
              onPressed: busy
                  ? null
                  : (uncertain ? () => _checkPayment() : _pay),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        children: [
          KingCheckoutPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  party.storeName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                reservationRow('活动', party.theme),
                reservationRow('活动时间', togetherTimeRange(party)),
                if (party.scheduleOnly && b == null)
                  reservationRow('活动标价', party.priceLabel),
                if (party.weeklyFriday && pending)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      fridaySeatingRules,
                      style: TextStyle(color: Colors.white70, height: 1.5),
                    ),
                  ),
                if (seatChoice case final choice?)
                  reservationRow(
                    '位置',
                    choice.tableRef == null
                        ? '系统随机分配座位'
                        : '自选座位 · ${party.tables.firstWhere((t) => t.ref == choice.tableRef).name}',
                  ),
                if (_offersSeatChoice && pending && !uncertain)
                  TextButton(
                    onPressed: busy ? null : _changeSeat,
                    child: const Text('重新选择座位'),
                  ),
                if (b?.status == 'paying') ...[
                  const Divider(color: Colors.white12),
                  reservationRow('原单优惠前金额', money(b!.payableMinor)),
                ] else if (b != null) ...[
                  const Divider(color: Colors.white12),
                  reservationRow('入场费用', money(b.basePriceMinor)),
                  if (b.ageSurchargeMinor > 0)
                    reservationRow('年龄附加费', money(b.ageSurchargeMinor)),
                  if (b.ageSurchargeMinor > 0 ||
                      coupons.isNotEmpty ||
                      party.allowCoins)
                    reservationRow('优惠前应付', money(b.payableMinor)),
                ],
              ],
            ),
          ),
          if (busy) const LinearProgressIndicator(color: kingCheckoutAccent),
          if (error != null)
            TextButton(
              onPressed: busy
                  ? null
                  : (_needsPaymentCheck ? () => _checkPayment() : _prepare),
              child: Text('$error · 重试'),
            ),
          if (b?.status == 'paid')
            reservationButton(
              '查看入场券',
              () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => TogetherTicketPage(
                    party: party,
                    removalRepository: widget.repository,
                    reload: widget.repository.admission,
                  ),
                ),
              ),
            )
          else if (b?.status == 'paying') ...[
            const Text('正在核对微信付款，名额和选用权益暂时保留。'),
            const SizedBox(height: 12),
            reservationButton('查询付款结果', busy ? null : () => _checkPayment()),
            TextButton(
              onPressed: busy ? null : () => _checkPayment(cancel: true),
              child: const Text('取消本次微信付款'),
            ),
          ] else if (pending) ...[
            if (amount > 0 || uncertain)
              KingCheckoutPanel(child: _paymentMethod()),
            if (coupons.isNotEmpty || party.allowCoins)
              KingCheckoutPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (coupons.isNotEmpty) _couponPicker(),
                    if (party.allowCoins)
                      TextField(
                        controller: coinsInput,
                        enabled: !busy && !uncertain,
                        onChanged: (_) => setState(() {}),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '使用金币（10金币抵1元）',
                        ),
                      ),
                  ],
                ),
              ),
            Text(
              uncertain
                  ? '付款结果待确认，请核对原操作，勿更换支付方式重复付款。'
                  : b!.payableMinor == 0
                  ? '确认后提交免费报名。'
                  : '待付款，尚未扣款或占位。',
              style: const TextStyle(color: Colors.white70, height: 1.5),
            ),
            if (party.rules.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                party.rules,
                style: const TextStyle(color: Colors.white60, height: 1.5),
              ),
            ],
          ] else if (b != null)
            const Text('该报名已取消或退款。'),
        ],
      ),
    );
  }

  Widget _paymentMethod() => DropdownButtonHideUnderline(
    child: DropdownButton<String>(
      value: method,
      isExpanded: true,
      dropdownColor: kingCheckoutSurface,
      icon: const Icon(Icons.chevron_right, color: kingCheckoutAccent),
      onChanged: busy || uncertain ? null : (v) => setState(() => method = v!),
      items: [
        if (_wechatAvailable)
          const DropdownMenuItem(value: 'wechat', child: Text('微信支付')),
        const DropdownMenuItem(
          value: 'store_balance',
          child: Text('本店储值（本金及可用赠送额）'),
        ),
        const DropdownMenuItem(value: 'platform_cash', child: Text('APP余额')),
      ],
    ),
  );

  Widget _couponPicker() => DropdownButton<String>(
    value: coupon?.ref ?? '',
    isExpanded: true,
    dropdownColor: kingCheckoutSurface,
    onChanged: busy || uncertain
        ? null
        : (v) => setState(
            () =>
                coupon = v == '' ? null : coupons.firstWhere((c) => c.ref == v),
          ),
    items: [
      const DropdownMenuItem(value: '', child: Text('不使用商家券')),
      for (final c in coupons)
        DropdownMenuItem(
          value: c.ref,
          child: Text(
            '${c.name} · 抵${money(c.discountMinor)}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
  );
}
