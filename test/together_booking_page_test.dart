import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/features/club/data/secure_together_play_repository.dart';
import 'package:kingclub/src/features/club/data/together_play.dart';
import 'package:kingclub/src/features/club/presentation/together_booking_page.dart';

import 'together_play_test.dart' show fixture;

void main() {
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
        if (id == 'K261004001992') {
          return {
            'result': {
              'bookingRef': 'order',
              'storeRef': 'fixture-store',
              'items': [],
            },
          };
        }
        expect(id, 'K261004001988');
        orders.add(Map.from(params));
        return {
          'result': {
            'bookingRef': 'order',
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
      }
      await tester.pumpWidget(const SizedBox());
    }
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
          if (id == 'K261004001992') {
            return {
              'result': {
                'bookingRef': params['bookingRef'],
                'storeRef': party.storeRef,
                'items': [
                  {'itemRef': 'coupon', 'name': '门店券', 'discountCents': '500'},
                ],
              },
            };
          }
          if (id == 'K261004001988') {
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
          if (id == 'K261004001992') {
            return {
              'result': {
                'bookingRef': params['bookingRef'],
                'storeRef': party.storeRef,
                'items': [],
              },
            };
          }
          expect(id, 'K261004001988');
          expect(params['partyRef'], party.ref);
          requests.add(params['requestRef'] as String);
          if (requests.length == 1) throw StateError('response lost');
          return {
            'result': {
              'bookingRef': 'test-booking',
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
