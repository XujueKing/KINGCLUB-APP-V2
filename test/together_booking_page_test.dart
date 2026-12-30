import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/features/club/data/secure_together_play_repository.dart';
import 'package:kingclub/src/features/club/data/together_play.dart';
import 'package:kingclub/src/features/club/presentation/together_booking_page.dart';
import 'package:kingclub/src/features/club/presentation/together_seat_cards.dart';

import 'together_play_test.dart' show fixture;

Map<String, dynamic> checkoutFixture(String bookingRef) => {
  'bookingRef': bookingRef,
  'storeRef': 'fixture-store',
  'items': [],
  'coins': '50',
  'platformCashCents': '6000',
  'storePrincipalCents': '20000',
  'storeGiftCents': '2000',
  'giftLimitBps': 2000,
  'storeEnabled': true,
  'platformEnabled': true,
  'wechatEnabled': true,
  'allowCoins': false,
};

void main() {
  testWidgets(
    'coupon, coins and enabled channels use the order balance limits',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final party = fixture();
      final payments = <Map>[];
      final repo = SecureTogetherPlayRepository(
        readSession: () async => {
          'account': {'userAccount': 'member'},
          'sessionId': 's',
          'apiKeyId': 'k',
          'apiKey': 'secret',
        },
        request: (id, params, _) async {
          if (id == 'K261004001991') {
            payments.add(params);
            throw StateError('response lost');
          }
          expect(id, 'K261004001988');
          return {
            'result': {
              'bookingRef': 'booking',
              'partyRef': party.ref,
              'status': 'pending',
              'quote': {
                'currency': 'CNY',
                'basePriceCents': '1000',
                'ageSurchargeCents': '0',
                'payableCents': '1000',
              },
              'checkout': {
                ...checkoutFixture('booking'),
                'allowCoins': true,
                'coins': '80',
                'storePrincipalCents': '500',
                'platformCashCents': '300',
                'wechatEnabled': false,
                'items': [
                  {'itemRef': 'voucher', 'name': '聚会券', 'discountCents': '500'},
                ],
              },
            },
          };
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherBookingPage(party: party, repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('本店储值不足，还差 ¥3.00'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.dragUntilVisible(
        find.text('APP余额'),
        find.byType(ListView).first,
        const Offset(0, -185),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('本单可用 ¥7.00'), findsOneWidget);
      expect(find.text('本单暂不可用'), findsOneWidget);
      await tester.tap(find.text('APP余额'));
      await tester.pumpAndSettle();
      expect(find.text('APP余额不足，还差 ¥7.00'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('不使用商家券'),
        find.byType(ListView).first,
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('不使用商家券'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('聚会券 · 抵¥5.00').last);
      await tester.pumpAndSettle();
      expect(find.text('APP余额不足，还差 ¥2.00'), findsOneWidget);
      expect(find.text('可用 80 枚，本单最多 50 枚'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '81');
      await tester.pump();
      expect(find.text('金币余额不足，可用 80 枚'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '51');
      await tester.pump();
      expect(find.text('本单最多可用 50 枚金币'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField), '50');
      await tester.pumpAndSettle();
      expect(find.byType(RadioListTile<String>), findsNothing);
      await tester.tap(find.text('确认抵扣报名'));
      await tester.pumpAndSettle();
      expect(payments.single['method'], 'free');
      expect(payments.single['coins'], '50');
      expect(payments.single['coupon']['itemRef'], 'voucher');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('only regular AA prompts for a seat before preparing an order', (
    tester,
  ) async {
    const tables = [
      TogetherActivityTable(
        ref: 'table',
        name: 'V2',
        capacity: 2,
        maleSeats: 1,
        femaleSeats: 1,
      ),
    ];
    final orders = <Map<String, dynamic>>[];
    final repo = SecureTogetherPlayRepository(
      readSession: () async => {
        'account': {'userAccount': 'member'},
        'sessionId': 's',
        'apiKeyId': 'k',
        'apiKey': 'secret',
      },
      request: (id, params, _) async {
        if (id == 'K261004001986') {
          return {
            'result': {
              'item': {
                'ref': params['partyRef'],
                'theme': '活动',
                if (params['partyRef'] == 'timed') ...{
                  'publisherType': 'official',
                  'autoSeatHours': 168,
                },
                'storeRef': 'fixture-store',
                'cityCode': '430200',
                'storeName': '门店',
                'description': '说明',
                'place': '地点',
                'startsAt': '2030-01-01T12:00:00.000Z',
                'endsAt': '2030-01-01T16:00:00.000Z',
                'backgroundUrl': 'https://example.test/a',
                'posterUrl': 'https://example.test/a',
                'capacity': 2,
                'confirmedCount': 0,
                'feeMode': 'aa',
                'priceCents': '9900',
                'myGender': 1,
                'myBookingStatus': 'pending',
                'myBookingRef': 'order',
                'eligibility': {
                  'eligible': true,
                  'reasons': [],
                  'payableCents': '9900',
                },
                'tables': [
                  {
                    'ref': 'new-table',
                    'name': '新卡座',
                    'capacity': 2,
                    'maleSeats': 1,
                    'femaleSeats': 1,
                    'participants': [],
                  },
                ],
              },
            },
          };
        }
        expect(id, 'K261004001988');
        expect(params['checkoutPage'], isTrue);
        orders.add(Map.from(params));
        if (orders.length == 3) throw StateError('response lost');
        return {
          'result': {
            'bookingRef': 'order',
            'checkout': checkoutFixture('order'),
            'partyRef': params['partyRef'],
            'status': 'pending',
            'quote': {
              'currency': 'CNY',
              'basePriceCents': '9900',
              'ageSurchargeCents': '0',
              'payableCents': '9900',
            },
          },
        };
      },
    );
    for (final weekly in [true, false]) {
      final party = fixture(weeklyFriday: weekly, tables: tables);
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherBookingPage(party: party, repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      if (weekly) {
        expect(orders.single.containsKey('seatChoice'), isFalse);
        expect(find.textContaining('周四中午 12:00（北京时间）统一配桌'), findsOneWidget);
        expect(find.text('重新选择座位'), findsNothing);
      } else {
        expect(find.text('自己选座'), findsOneWidget);
        expect(find.text('系统随机'), findsOneWidget);
        await tester.tap(find.text('确认选座，继续报名'));
        await tester.pumpAndSettle();
        expect(orders.last['seatChoice'], {'mode': 'random'});
        expect(find.text('重新选择座位'), findsOneWidget);
        await tester.tap(find.text('重新选择座位'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('自己选座'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(TogetherMemberAvatar).first);
        await tester.pump();
        await tester.tap(find.text('确认选座，继续报名'));
        await tester.pumpAndSettle();
        expect(orders.last['seatChoice'], {
          'mode': 'selected',
          'tableRef': 'new-table',
          'seatIndex': 0,
        });
        expect(find.text('自选座位 · 新卡座 · 1 号'), findsOneWidget);
        expect(find.text('确认付款'), findsNothing);
        await tester.tap(find.textContaining('重试'));
        await tester.pumpAndSettle();
        expect(orders[3], orders[2]);
        expect(find.text('确认付款'), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
    }
    final timed = await repo.detail('timed');
    await tester.pumpWidget(
      MaterialApp(
        home: TogetherBookingPage(party: timed, repository: repo),
      ),
    );
    await tester.pumpAndSettle();
    expect(orders.last['partyRef'], 'timed');
    expect(orders.last.containsKey('seatChoice'), isFalse);
    expect(find.textContaining('2029-12-25 20:00（北京时间）统一分桌'), findsOneWidget);
    expect(find.text('重新选择座位'), findsNothing);
    expect(find.text('自己选座'), findsNothing);
    expect(find.text('系统随机'), findsNothing);
  });

  testWidgets(
    'lost store balance response queries the original booking without another debit',
    (tester) async {
      final party = fixture();
      final payments = <Map<String, dynamic>>[];
      final checks = <Map<String, dynamic>>[];
      final repo = SecureTogetherPlayRepository(
        readSession: () async => {
          'account': {'userAccount': 'member'},
          'sessionId': 's',
          'apiKeyId': 'k',
          'apiKey': 'secret',
        },
        request: (id, params, _) async {
          if (id == 'K261004001988') {
            return {
              'result': {
                'bookingRef': 'booking',
                'partyRef': party.ref,
                'status': 'pending',
                'checkout': {
                  ...checkoutFixture('booking'),
                  'items': [
                    {
                      'itemRef': 'coupon',
                      'name': '门店券',
                      'discountCents': '500',
                    },
                  ],
                },
                'quote': {
                  'currency': 'CNY',
                  'basePriceCents': '1000',
                  'ageSurchargeCents': '0',
                  'payableCents': '1000',
                },
              },
            };
          }
          if (id == 'K261004001991') {
            payments.add(Map.from(params));
            throw StateError('response lost');
          }
          expect(id, 'K261004001995');
          checks.add(Map.from(params));
          return {
            'result': {
              'bookingRef': 'booking',
              'status': 'paid',
              'receipt': {
                'bookingRef': 'booking',
                'paymentRef': 'booking',
                'partyRef': party.ref,
                'storeRef': party.storeRef,
                'currency': 'CNY',
                'method': 'store_balance',
                'totalCents': '1000',
                'coinsUsed': '0',
                'couponDiscountCents': '500',
                'coupon': {'itemRef': 'coupon'},
              },
            },
          };
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        TogetherBookingPage(party: party, repository: repo),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('不使用商家券'));
      await tester.tap(find.text('不使用商家券'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('门店券 · 抵¥5.00').last);
      await tester.pumpAndSettle();
      expect(find.text('抵扣后应付'), findsOneWidget);
      expect(find.text('¥5.00'), findsOneWidget);
      await tester.ensureVisible(find.text('确认付款'));
      await tester.tap(find.text('确认付款'));
      await tester.pumpAndSettle();
      expect(find.text('核对原付款结果'), findsOneWidget);
      expect(
        tester
            .widgetList<RadioListTile<String>>(
              find.byType(RadioListTile<String>),
            )
            .every((tile) => tile.enabled == false),
        isTrue,
      );
      expect(
        tester
            .widgetList<DropdownButton<String>>(
              find.byType(DropdownButton<String>),
            )
            .every((dropdown) => dropdown.onChanged == null),
        isTrue,
      );
      await tester.ensureVisible(find.text('核对原付款结果'));
      await tester.tap(find.text('核对原付款结果'));
      await tester.pumpAndSettle();
      expect(checks, [
        {'bookingRef': 'booking', 'action': 'query'},
      ]);
      expect(payments.single['coupon'], {
        'itemRef': 'coupon',
        'expectedDiscountCents': '500',
      });
      expect(find.text('open'), findsOneWidget);
      expect(find.byType(TogetherBookingPage), findsNothing);
    },
  );

  testWidgets(
    'lost preparation response retries the same request and stays unpaid',
    (tester) async {
      final party = fixture();
      final requests = <String>[];
      final repository = SecureTogetherPlayRepository(
        readSession: () async => {
          'account': {'userAccount': 'test-member'},
          'sessionId': 'test-session',
          'apiKeyId': 'test-key',
          'apiKey': 'test-only',
        },
        request: (id, params, _) async {
          expect(id, 'K261004001988');
          expect(params['partyRef'], party.ref);
          requests.add(params['requestRef'] as String);
          if (requests.length == 1) throw StateError('response lost');
          return {
            'result': {
              'bookingRef': 'test-booking',
              'checkout': checkoutFixture('test-booking'),
              'partyRef': party.ref,
              'status': 'pending',
              'quote': {
                'currency': 'CNY',
                'basePriceCents': '15000',
                'ageSurchargeCents': '1000',
                'payableCents': '16000',
              },
            },
          };
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherBookingPage(party: party, repository: repository),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('重试'));
      await tester.pumpAndSettle();
      expect(requests.length, 2);
      expect(requests.first, requests.last);
      expect(find.text('优惠前应付'), findsOneWidget);
      expect(find.text('年龄附加费'), findsOneWidget);
      expect(find.text('¥10.00'), findsOneWidget);
      expect(find.text('¥160.00'), findsNWidgets(2));
      expect(find.textContaining('尚未扣款或占位'), findsOneWidget);
      expect(find.text('查看入场券'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
