import 'package:kingclub/src/core/formatters/money.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fluwx/fluwx.dart' show FluwxCancelable;

import '../../commerce/data/ios_wechat_payment.dart';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../auth/domain/auth_repository.dart';
import '../../home/presentation/home_content_cards.dart' show homeLocale;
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
  late String? _bookingRef = widget.party.bookingRef;
  TogetherCheckoutOptions? checkout;
  TogetherSeatChoice? seatChoice;
  String? _seatLabel;
  bool get _offersSeatChoice =>
      !widget.party.autoSeating && widget.party.tables.isNotEmpty;
  bool busy = false;
  String? error;
  String? method = 'store_balance';
  final coinsInput = TextEditingController(text: '0');
  bool uncertain = false;
  bool get _needsPaymentCheck => uncertain || booking?.status == 'paying';
  int? sentCoins;
  String? sentMethod;
  TogetherCoupon? coupon, sentCoupon;

  @override
  void dispose() {
    _poll?.cancel();
    _wechatReturn?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    coinsInput.dispose();
    super.dispose();
  }

  Future<void> _pay(int coins, int amount) async {
    final b = booking;
    if (busy || uncertain || b == null || b.status != 'pending') return;
    final selectedCoupon = coupon;
    final selected = amount == 0 ? 'free' : method!;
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
        await _applyPayment(result);
        if (!mounted) return;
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
                    'TOGETHER_CONTRACT_FORBIDDEN',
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
        packageInfo: party.packageInfo,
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
      booking = null;
      checkout = null;
    });
    try {
      if (_offersSeatChoice && seatChoice == null) {
        final value = await showTogetherSeatPicker(context, widget.party);
        if (!mounted) return;
        if (value == null) {
          Navigator.pop(context);
          return;
        }
        _selectSeat(value, widget.party);
      }
      final result = await widget.repository.prepareBooking(
        widget.party.ref,
        storeRef: widget.party.storeRef,
        requestRef: requestRef,
        seatChoice: seatChoice,
      );
      if (_bookingRef != null && result.ref != _bookingRef) {
        throw const AuthFailure('TOGETHER_BOOKING_CHANGED', '订单已变化，请返回刷新');
      }
      if (mounted) {
        setState(() {
          _bookingRef = result.ref;
          booking = result;
          if (result.status == 'pending') _setCheckout(result.checkout!);
          if (result.status == 'paying') {
            uncertain = true;
            sentMethod = 'wechat';
          }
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

  void _setCheckout(TogetherCheckoutOptions options) {
    checkout = options;
    if (method == 'store_balance' && !options.storeEnabled ||
        method == 'platform_cash' && !options.platformEnabled ||
        method == 'wechat' && (!options.wechatEnabled || !_wechatAvailable)) {
      method = null;
    }
    if (coupon == null) return;
    final current = options.coupons
        .where((c) => c.ref == coupon!.ref)
        .firstOrNull;
    if (current?.discountMinor == coupon!.discountMinor) coupon = current;
  }

  void _selectSeat(TogetherSeatChoice choice, TogetherParty source) {
    seatChoice = choice;
    _seatLabel = choice.tableRef == null
        ? '系统随机分配座位'
        : '自选座位 · ${source.tables.firstWhere((t) => t.ref == choice.tableRef).name} · ${choice.seatIndex! + 1} 号';
  }

  Future<void> _changeSeat() async {
    if (busy ||
        uncertain ||
        (booking != null && booking?.status != 'pending')) {
      return;
    }
    setState(() => busy = true);
    try {
      final fresh = await widget.repository.detail(widget.party.ref);
      if (!mounted) return;
      if (fresh.autoSeating ||
          fresh.storeRef != widget.party.storeRef ||
          (fresh.bookingRef != null && fresh.bookingRef != _bookingRef)) {
        booking = null;
        checkout = null;
        throw const AuthFailure('TOGETHER_BOOKING_CHANGED', '订单已变化，请返回刷新');
      }
      final choice = await showTogetherSeatPicker(context, fresh);
      if (!mounted || choice == null) return;
      _selectSeat(choice, fresh);
    } catch (e) {
      if (mounted) {
        setState(() => error = e is AuthFailure ? e.message : '暂时无法读取座位');
      }
      return;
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

  Future<void> _applyPayment(TogetherWechatResult result) async {
    if (!mounted || booking == null) return;
    final b = booking!;
    setState(() {
      booking = TogetherBooking(
        ref: b.ref,
        packageInfo: b.packageInfo,
        partyRef: b.partyRef,
        status: result.status,
        basePriceMinor: b.basePriceMinor,
        ageSurchargeMinor: b.ageSurchargeMinor,
        payableMinor: b.payableMinor,
      );
      uncertain = result.status == 'paying';
      if (result.status == 'pending') checkout = null;
      error = result.status == 'paying' ? '正在核对微信付款，请勿重复付款' : null;
    });
    if (result.status == 'paid') Navigator.pop(context);
    if (result.status == 'pending') {
      try {
        final options = await widget.repository.checkoutOptions(
          b,
          widget.party.storeRef,
        );
        if (mounted) setState(() => _setCheckout(options));
      } catch (_) {
        if (mounted) setState(() => error = '暂时无法更新商家券和余额');
      }
    }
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
      await _applyPayment(result);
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

  String? _paymentProblem(
    TogetherCheckoutOptions o,
    int amount,
    int coins,
    int limit,
  ) {
    if (coupon != null && !o.coupons.contains(coupon)) return '原商家券已变更，请重新选择';
    if (coins > o.coins) return '金币余额不足，可用 ${o.coins} 枚';
    if (coins > limit) return '本单最多可用 $limit 枚金币';
    if (amount == 0) return null;
    switch (method) {
      case null:
        if (!o.storeEnabled &&
            !o.platformEnabled &&
            (!o.wechatEnabled || !_wechatAvailable)) {
          return '本单暂无可用付款方式，请稍后重试';
        }
        return '请选择可用的付款方式';
      case 'store_balance':
        final available = o.availableStoreMinor(amount);
        if (amount > available) return '本店储值不足，还差 ${money(amount - available)}';
      case 'platform_cash':
        if (amount > o.platformCashMinor) {
          return 'APP余额不足，还差 ${money(amount - o.platformCashMinor)}';
        }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final party = widget.party;
    final b = booking;
    final pending = b?.status == 'pending';
    final package = b == null ? party.packageInfo : b.packageInfo;
    final options = pending ? checkout : null;
    final coupons = options?.coupons ?? const <TogetherCoupon>[];
    final coins = int.tryParse(coinsInput.text) ?? 0;
    final staleCoupon = coupon != null && !coupons.contains(coupon);
    final afterCoupon =
        (b?.payableMinor ?? 0) - (staleCoupon ? 0 : coupon?.discountMinor ?? 0);
    final coinLimit = options != null && options.allowCoins
        ? (afterCoupon ~/ 10).clamp(0, options.coins)
        : 0;
    final amount = afterCoupon - (coins <= coinLimit ? coins * 10 : 0);
    final problem = options != null && !uncertain
        ? _paymentProblem(options, amount, coins, coinLimit)
        : null;
    return Scaffold(
      backgroundColor: kingCheckoutBackground,
      appBar: kingAppBar(
        context: context,
        title: Text(party.weeklyFriday ? '确认付款' : '确认报名'),
        backgroundColor: kingCheckoutBackground,
        foregroundColor: Colors.white,
        leading: KingBackButton(onPressed: () => Navigator.pop(context)),
      ),
      bottomNavigationBar: options != null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (problem != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: Text(
                      problem,
                      style: const TextStyle(color: Colors.orangeAccent),
                    ),
                  ),
                KingCheckoutFooter(
                  amountLabel: '抵扣后应付',
                  amount: coins > coinLimit || staleCoupon
                      ? '—'
                      : money(amount),
                  action: uncertain
                      ? '核对原付款结果'
                      : b!.payableMinor == 0
                      ? '确认免费报名'
                      : amount == 0
                      ? '确认抵扣报名'
                      : '确认付款',
                  onPressed: busy || problem != null
                      ? null
                      : (uncertain
                            ? () => _checkPayment()
                            : () => _pay(coins, amount)),
                ),
              ],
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
                reservationRow(
                  reservationText(
                    context,
                    '本人名额|My admission|本人名額|สิทธิ์เข้าร่วมของฉัน',
                  ),
                  reservationText(context, '1 人|1 person|1 人|1 คน'),
                ),
                if (package != null) ...[
                  const Divider(color: Colors.white12),
                  Text(
                    reservationText(
                      context,
                      '活动套餐|Event package|活動套餐|แพ็กเกจกิจกรรม',
                    ),
                    style: const TextStyle(color: Colors.white60, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    package.summary(homeLocale(context)),
                    style: const TextStyle(height: 1.5),
                  ),
                  const SizedBox(height: 8),
                ],
                if (party.scheduleOnly && b == null)
                  reservationRow(
                    party.personalQuoteLabel == null ? '活动标价' : '本人优惠前金额',
                    party.personalQuoteLabel ?? party.priceLabel,
                  ),
                if (party.autoSeating && pending)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      party.autoSeatNotice ?? fridaySeatingRules,
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.5,
                      ),
                    ),
                  ),
                if (_seatLabel != null) reservationRow('位置', _seatLabel!),
                if (_offersSeatChoice &&
                    (pending || (b == null && seatChoice != null)) &&
                    !uncertain)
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
                      options?.allowCoins == true)
                    reservationRow('优惠前应付', money(b.payableMinor)),
                  if (pending)
                    Text(
                      uncertain
                          ? '付款结果待确认，请核对原操作，勿更换支付方式重复付款。'
                          : b.payableMinor == 0
                          ? '确认后提交免费报名。'
                          : '待付款，尚未扣款或占位。',
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.5,
                      ),
                    ),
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
            if (options != null &&
                (coupons.isNotEmpty ||
                    coupon != null ||
                    options.allowCoins && b!.payableMinor > 0 ||
                    coins > 0))
              KingCheckoutPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (coupons.isNotEmpty || coupon != null)
                      _couponPicker(coupons),
                    if (options.allowCoins || coins > 0)
                      TextField(
                        controller: coinsInput,
                        enabled: !busy && !uncertain,
                        onChanged: (_) => setState(() {}),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(9),
                        ],
                        decoration: InputDecoration(
                          labelText: '使用金币（10金币抵1元）',
                          helperText: '可用 ${options.coins} 枚，本单最多 $coinLimit 枚',
                          helperMaxLines: 2,
                        ),
                      ),
                  ],
                ),
              ),
            if (options != null && (amount > 0 || uncertain))
              _paymentMethods(options, amount),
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

  Widget _paymentMethods(TogetherCheckoutOptions options, int amount) {
    Widget channel(String value, String name, String note, bool enabled) =>
        RadioListTile<String>(
          value: value,
          enabled: enabled && !busy && !uncertain,
          activeColor: kingCheckoutAccent,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.trailing,
          title: Text(name, style: const TextStyle(color: Colors.white)),
          subtitle: Text(note, style: const TextStyle(color: Colors.white60)),
        );
    return KingCheckoutPanel(
      padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
      child: RadioGroup<String>(
        groupValue: method,
        onChanged: (value) => setState(() => method = value),
        child: Column(
          children: [
            channel(
              'store_balance',
              '本店储值',
              options.storeEnabled
                  ? '本金及赠送额本单可用 ${money(options.availableStoreMinor(amount))}'
                  : '本单暂不可用',
              options.storeEnabled,
            ),
            channel(
              'platform_cash',
              'APP余额',
              options.platformEnabled
                  ? '可用 ${money(options.platformCashMinor)}'
                  : '本单暂不可用',
              options.platformEnabled,
            ),
            channel(
              'wechat',
              '微信支付',
              !options.wechatEnabled
                  ? '本单暂不可用'
                  : _wechatAvailable
                  ? '可用'
                  : '当前设备不可用',
              options.wechatEnabled && _wechatAvailable,
            ),
          ],
        ),
      ),
    );
  }

  Widget _couponPicker(List<TogetherCoupon> coupons) => DropdownButton<String>(
    value: coupon != null && !coupons.contains(coupon)
        ? null
        : coupon?.ref ?? '',
    hint: const Text('原券已变更，请重新选择'),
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
