import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/core/design_system/king_localizations.dart';
import 'package:kingclub/src/core/design_system/king_theme.dart';
import 'package:kingclub/src/features/auth/domain/auth_repository.dart';
import 'package:kingclub/src/features/club/presentation/party_allocation_page.dart';

const _party = {
  'ref': 'fri_20270101_store',
  'theme': '周五派对',
  'startsAt': '2027-01-01T12:00:00.000Z',
  'status': 'cancelled',
};

const _adjustments = {
  'subsidyCents': '500',
  'couponCents': '200',
  'reversedPendingCents': '9950',
  'compensationCents': '0',
  'participantCompensationCents': '0',
  'restoredStoreCents': '0',
  'merchantFeeCents': '125',
  'reversedFeeCents': '125',
};

Future<void> _mount(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      locale: kingSupportedLocales.first,
      supportedLocales: kingSupportedLocales,
      localizationsDelegates: kingLocalizationDelegates,
      theme: KingTheme.dark,
      home: page,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Historical event accounts keep full totals when paging through refunds',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      await _mount(
        tester,
        PartyAllocationPage(
          storeRef: 'store',
          call: (input) async {
            calls.add(input);
            final page = input['page'];
            final scope = {'storeRef': 'store', 'page': page};
            if (input['action'] == 'workspace') return {...scope, 'items': []};
            if (input['action'] == 'receivableParties') {
              return {
                ...scope,
                'items': [_party],
                'hasMore': false,
              };
            }
            final refunded = page == 0;
            return {
              ...scope,
              'partyRef': _party['ref'],
              'hasMore': refunded,
              'summary': {
                ..._adjustments,
                'orderCount': 21,
                'admittedCount': 0,
                'pendingCount': 1,
                'settledCount': 0,
                'refundedCount': 20,
                'processingCount': 1,
                'reviewCount': 0,
                'platformCashCents': '9450',
                'wechatCents': '7600',
                'storeBalanceCents': '0',
                'pendingCents': '7600',
                'expectedRefundCents': '17050',
                'refundCents': '9450',
              },
              'items': [
                {
                  ..._adjustments,
                  'number': refunded ? 1 : 21,
                  'paidAt': '2026-12-31T05:10:00.000Z',
                  'method': refunded ? 'platform_cash' : 'wechat',
                  'paidCents': refunded ? '9450' : '7600',
                  'admitted': false,
                  'settlementStatus': refunded ? 'not_due' : 'pending',
                  'pendingCents': refunded ? '0' : '7600',
                  'refundStatus': refunded ? 'refunded' : 'processing',
                  'expectedRefundCents': refunded ? '9450' : '7600',
                  'refundCents': refunded ? '9450' : '0',
                },
              ],
            };
          },
        ),
      );
      await tester.tap(find.text('活动对账'));
      await tester.pumpAndSettle();
      expect(find.text('2027-01-01 20:00 · 已取消'), findsOneWidget);
      await tester.tap(find.text('周五派对'));
      await tester.pumpAndSettle();
      expect(find.text('¥76.00'), findsOneWidget);
      expect(find.text('¥170.50'), findsOneWidget);
      expect(find.text('¥94.50'), findsOneWidget);
      final more = find.text('本场收款与冲正');
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text('已冲回待结算'), findsOneWidget);
      expect(find.text('已冲正佣金'), findsOneWidget);
      expect(find.text('¥1.25'), findsNWidgets(2));
      await tester.tap(find.text('下一页'));
      await tester.pumpAndSettle();
      expect(find.text('¥170.50'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('第 21 笔 · 微信支付'), 180);
      await tester.pumpAndSettle();
      expect(find.textContaining('退款处理中'), findsOneWidget);
      expect(calls.map((v) => v['action']), [
        'workspace',
        'receivableParties',
        'receivables',
        'receivables',
      ]);
      expect(calls.last, {
        'action': 'receivables',
        'storeRef': 'store',
        'partyRef': _party['ref'],
        'page': 1,
      });
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'A direct session link shows loss of store owner access without reporting zero revenue',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      await _mount(
        tester,
        PartyAllocationDetailPage(
          storeRef: 'store',
          partyRef: _party['ref']!,
          call: (input) async {
            calls.add(input);
            if (input['action'] == 'detail') {
              return {
                'storeRef': 'store',
                'party': {..._party, 'status': 'published', 'canAssign': false},
                'members': [],
                'tables': [],
              };
            }
            throw const AuthFailure('PARTY_ALLOCATION_FORBIDDEN', '仅店主可查看对账');
          },
        ),
      );
      await tester.tap(find.text('本场对账'));
      await tester.pumpAndSettle();
      expect(calls.last, {
        'action': 'receivables',
        'storeRef': 'store',
        'partyRef': _party['ref'],
        'page': 0,
      });
      expect(find.text('仅店主可查看对账'), findsOneWidget);
      expect(find.text('门店待结算'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
