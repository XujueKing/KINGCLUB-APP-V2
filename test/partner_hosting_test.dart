import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/features/partners/data/partner_repository.dart';
import 'package:kingclub/src/features/partners/presentation/partner_hosting_page.dart';

const _party = {
  'partyRef': 'event-1',
  'theme': '周五交友局',
  'startsAt': '2027-01-01T12:00:00.000Z',
  'endsAt': '2027-01-01T18:00:00.000Z',
};
const _terms = '本场带局报价 300 元\n开场前到店，核对报名名单。';
const _offer = <String, dynamic>{
  ..._party,
  'storeName': 'KING CLUB',
  'taskRef': 'task-1',
  'memberId': 'KM123',
  'name': '小林',
  'description': _terms,
  'status': 'offered',
  'partyStatus': 'published',
  'phase': 'upcoming',
  'refunds': 'clear',
  'claimedAt': null,
};

Widget _page(PartnerCall call, {String? store}) => MaterialApp(
  locale: const Locale('zh', 'CN'),
  supportedLocales: const [Locale('zh', 'CN')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: ThemeData.dark(),
  home: PartnerHostingPage(call: call, storeRef: store),
);

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'owner verifies the KM account, confirms the original offer and can withdraw it',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      var page = 0;
      final lists = [
        [],
        [_offer],
        [
          {..._offer, 'status': 'withdrawn'},
        ],
      ];
      await tester.pumpWidget(
        _page((p) async {
          calls.add(p);
          return switch (p['action']) {
            'hosting_list' => {'items': lists[page++], 'hasMore': false},
            'hosting_parties' => {
              'items': [_party],
              'hasMore': false,
            },
            'referrer' => {
              'referrer': {'memberId': 'KM123', 'name': '小林', 'level': 3},
            },
            _ => {},
          };
        }, store: 'venue'),
      );
      await tester.pumpAndSettle();
      await _tap(tester, '登记带局');
      expect(calls.last, {
        'action': 'hosting_parties',
        'storeRef': 'venue',
        'page': 0,
      });
      await _tap(tester, '周五交友局');
      final id = find.byType(TextFormField).first;
      final send = find.widgetWithText(FilledButton, '发送约定');
      await tester.enterText(id, 'km123');
      await _tap(tester, '核对');
      expect(calls.last, {'action': 'referrer', 'memberId': 'KM123'});
      expect(find.text('小林 · KM123'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).last, _terms);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
      await tester.enterText(id, 'KM999');
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      expect(find.text('小林 · KM123'), findsNothing);
      await tester.enterText(id, 'KM123');
      await _tap(tester, '核对');
      await _tap(tester, '发送约定');
      expect(find.text('请核对场次、带局人和报价。'), findsOneWidget);
      expect(calls.last['action'], 'referrer');
      await _tap(tester, '确认');
      expect(calls[calls.length - 2], {
        'action': 'hosting_offer',
        'storeRef': 'venue',
        'memberId': 'KM123',
        'partyRef': 'event-1',
        'description': _terms,
        'requestId': isA<String>(),
      });
      expect(calls.last, {
        'action': 'hosting_list',
        'storeRef': 'venue',
        'page': 0,
      });
      expect(find.text(_terms), findsOneWidget);
      expect(find.text('确认领取'), findsNothing);
      await _tap(tester, '撤回');
      await _tap(tester, '确认');
      expect(calls[calls.length - 2], {
        'action': 'hosting_withdraw',
        'taskRef': 'task-1',
        'storeRef': 'venue',
      });
      expect(find.text('已撤回'), findsOneWidget);
      expect(find.text('撤回'), findsNothing);
    },
  );

  testWidgets(
    'host sees Beijing dates and pending refunds, then accepts without posting earnings',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final calls = <Map<String, dynamic>>[];
      final lists = [
        [_offer],
        [
          {
            ..._offer,
            'status': 'claimed',
            'refunds': 'processing',
            'claimedAt': '2026-12-31T22:15:00Z',
          },
        ],
      ];
      await tester.pumpWidget(
        _page((p) async {
          calls.add(p);
          if (p['action'] == 'hosting_list') {
            return {'items': lists.removeAt(0), 'hasMore': false};
          }
          return {};
        }),
      );
      await tester.pumpAndSettle();
      expect(calls.single, {'action': 'hosting_list', 'page': 0});
      expect(find.text('登记带局'), findsNothing);
      expect(find.text('2027-01-01 20:00 – 2027-01-02 02:00'), findsOneWidget);
      expect(find.text('收退款核对中'), findsNothing);
      await _tap(tester, '确认领取');
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('尚未入账'),
        ),
        findsOneWidget,
      );
      await _tap(tester, '确认');
      expect(calls[1], {'action': 'hosting_claim', 'taskRef': 'task-1'});
      expect(calls.last, {'action': 'hosting_list', 'page': 0});
      expect(find.text('已领取 · 2027-01-01 06:15'), findsOneWidget);
      expect(find.text('收退款核对中'), findsOneWidget);
      expect(find.text('确认领取'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'only upcoming offers can be declined, history pages retain refund review',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      final history = {
        ..._offer,
        'taskRef': 'task-2',
        'status': 'claimed',
        'name': null,
        'phase': 'cancelled',
        'partyStatus': 'cancelled',
        'refunds': 'review',
      };
      await tester.pumpWidget(
        _page((p) async {
          calls.add(p);
          if (p['action'] == 'hosting_decline') return {};
          if (p['page'] == 1) {
            return {
              'items': [_offer],
              'hasMore': false,
            };
          }
          return {
            'items': [history],
            'hasMore': true,
          };
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('退款待复核'), findsOneWidget);
      expect(find.text('拒绝'), findsNothing);
      await _tap(tester, '加载更多');
      expect(calls.last, {'action': 'hosting_list', 'page': 1});
      await _tap(tester, '拒绝');
      await _tap(tester, '确认');
      expect(calls[2], {'action': 'hosting_decline', 'taskRef': 'task-1'});
      expect(calls.last, {'action': 'hosting_list', 'page': 0});
    },
  );
}
