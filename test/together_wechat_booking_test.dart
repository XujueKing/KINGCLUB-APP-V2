import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/features/club/data/secure_together_play_repository.dart';
import 'package:kingclub/src/features/club/presentation/together_booking_page.dart';

import 'together_booking_page_test.dart' show checkoutFixture;
import 'together_play_test.dart' show fixture;

void main() {
  final session = <String, dynamic>{
    'account': {'userAccount': 'member'},
    'sessionId': 's',
    'apiKeyId': 'k',
    'apiKey': 'secret',
  };
  const booking = TogetherBooking(
    ref: 'booking',
    partyRef: 'party',
    status: 'paying',
    basePriceMinor: 1000,
    ageSurchargeMinor: 0,
    payableMinor: 1000,
  );

  test('query only sends the booking and verifies the original store, method and discount', () async {
    final receipt = {
      'bookingRef': booking.ref,
      'paymentRef': booking.ref,
      'partyRef': booking.partyRef,
      'storeRef': 'another-store',
      'method': 'wechat',
      'currency': 'CNY',
      'totalCents': '1000',
      'coinsUsed': '0',
    };
    final repo = SecureTogetherPlayRepository(
      readSession: () async => session,
      request: (id, params, _) async {
        expect(id, 'K261004001995');
        expect(params, {'action': 'query', 'bookingRef': 'booking'});
        return {
          'result': {
            'bookingRef': booking.ref,
            'status': 'paid',
            'receipt': receipt,
          },
        };
      },
    );
    await expectLater(
      repo.wechatBooking(booking, action: 'query', storeRef: 'store'),
      throwsA(anything),
    );
    Future<TogetherWechatResult> checkBalance() => repo.wechatBooking(
      booking,
      action: 'query',
      storeRef: 'store',
      expectedMethod: 'platform_cash',
      coins: 10,
    );
    receipt['storeRef'] = 'store';
    receipt['coinsUsed'] = '10';
    await expectLater(checkBalance(), throwsA(anything));
    receipt['method'] = 'platform_cash';
    receipt['coinsUsed'] = '0';
    await expectLater(checkBalance(), throwsA(anything));
    receipt['coinsUsed'] = '10';
    expect((await checkBalance()).status, 'paid');
  });

  test(
    'prepare preserves coupon and coins and does not treat SDK payload as paid',
    () async {
      final repo = SecureTogetherPlayRepository(
        readSession: () async => session,
        request: (_, params, _) async {
          expect(params['expectedCents'], '1000');
          expect(params['coins'], '10');
          expect(params['coupon'], {
            'itemRef': 'coupon',
            'expectedDiscountCents': '200',
          });
          return {
            'result': {
              'bookingRef': 'booking',
              'status': 'paying',
              'payment': {
                'appId': 'app',
                'partnerId': 'merchant',
                'prepayId': 'prepay',
                'packageValue': 'Sign=WXPay',
                'nonceStr': 'nonce',
                'timeStamp': '123',
                'sign': 'signature',
              },
            },
          };
        },
      );
      final result = await repo.wechatBooking(
        booking,
        action: 'prepare',
        storeRef: 'store',
        coins: 10,
        coupon: const TogetherCoupon(
          ref: 'coupon',
          name: '券',
          discountMinor: 200,
        ),
      );
      expect(result.status, 'paying');
      expect(result.payment?['prepayId'], 'prepay');
    },
  );

  testWidgets(
    'an order already paying queries WeChat before selecting a seat or preparing another payment',
    (tester) async {
      final requests = <Object>[];
      final party = fixture(
        ref: 'fri_20261218_store',
        bookingStatus: 'paying',
        bookingRef: 'original',
        bookingPayableMinor: 9900,
      );
      final repo = SecureTogetherPlayRepository(
        readSession: () async => session,
        request: (id, params, _) async {
          requests.add({id: params});
          return {
            'result': {'bookingRef': 'original', 'status': 'paying'},
          };
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherBookingPage(party: party, repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(requests, [
        {
          'K261004001995': {'bookingRef': 'original', 'action': 'query'},
        },
      ]);
      expect(find.text('查询付款结果'), findsOneWidget);
      expect(find.byType(RadioListTile<String>), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'reopening locks methods until cancellation and a lost retry only polls the original booking',
    (tester) async {
      final party = fixture();
      var status = 'paying';
      final actions = <String>[];
      final repo = SecureTogetherPlayRepository(
        readSession: () async => session,
        request: (id, params, _) async {
          if (id == 'K261004001988') {
            return {
              'result': {
                'bookingRef': 'booking',
                'partyRef': party.ref,
                'status': status,
                'quote': {
                  'currency': 'CNY',
                  'basePriceCents': '1000',
                  'ageSurchargeCents': '0',
                  'payableCents': '1000',
                },
              },
            };
          }
          if (id == 'K261004001992') {
            expect(params, {'bookingRef': 'booking'});
            return {
              'result': {...checkoutFixture('booking'), 'storeEnabled': false},
            };
          }
          expect(id, 'K261004001995');
          actions.add(params['action'] as String);
          if (params['action'] == 'cancel') status = 'pending';
          if (params['action'] == 'prepare') throw StateError('response lost');
          return {
            'result': {'bookingRef': 'booking', 'status': status},
          };
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherBookingPage(party: party, repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RadioListTile<String>), findsNothing);
      await tester.tap(find.text('查询付款结果'));
      await tester.pumpAndSettle();
      expect(find.text('查看入场券'), findsNothing);
      expect(find.byType(RadioListTile<String>), findsNothing);
      await tester.tap(find.text('取消本次微信付款'));
      await tester.pumpAndSettle();
      expect(actions, ['query', 'cancel']);
      expect(find.byType(RadioListTile<String>), findsNWidgets(3));
      expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        isNull,
      );
      expect(find.text('请选择可用的付款方式'), findsOneWidget);
      expect(find.text('本单暂不可用'), findsOneWidget);
      expect(find.textContaining('尚未扣款或占位'), findsOneWidget);
      await tester.ensureVisible(find.text('微信支付'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('微信支付'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        'wechat',
      );
      await tester.tap(find.text('确认付款'));
      await tester.pumpAndSettle();
      expect(find.text('核对原付款结果'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(actions, ['query', 'cancel', 'prepare', 'query']);
      expect(find.text('确认付款'), findsOneWidget);
      expect(find.text('查看入场券'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
