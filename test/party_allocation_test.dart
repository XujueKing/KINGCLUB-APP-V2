import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/core/design_system/king_localizations.dart';
import 'package:kingclub/src/core/design_system/king_theme.dart';
import 'package:kingclub/src/features/club/presentation/friday_schedule_page.dart';
import 'package:kingclub/src/features/club/presentation/party_allocation_page.dart';

Map<String, dynamic> detail({bool assigned = false}) => {
  'storeRef': 'store',
  'party': {'ref': 'party', 'theme': '周末AA邀请', 'canAssign': true},
  'tables': [
    {
      'ref': 'v1',
      'name': 'V1',
      'capacity': 4,
      'assignedCount': assigned ? 1 : 0,
      'active': true,
    },
  ],
  'members': [
    {
      'bookingRef': '00000000-0000-4000-8000-000000000002',
      'nickname': '顾客甲',
      'admitted': false,
      'tableRef': assigned ? 'v1' : null,
      'tableName': assigned ? 'V1' : null,
    },
    {
      'bookingRef': '00000000-0000-4000-8000-000000000003',
      'nickname': '顾客乙',
      'admitted': true,
      'tableRef': 'v1',
      'tableName': 'V1',
    },
  ],
};
Future<void> mount(
  WidgetTester t,
  Widget page, {
  Size size = const Size(390, 844),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    MaterialApp(
      locale: kingSupportedLocales.first,
      supportedLocales: kingSupportedLocales,
      localizationsDelegates: kingLocalizationDelegates,
      theme: KingTheme.dark,
      home: page,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  final friday = {
    'partyRef': 'fri_20270101_store',
    'theme': '99元周五卡颜派对',
    'startsAt': '2027-01-01T12:00:00.000Z',
    'endsAt': '2027-01-01T18:00:00.000Z',
    'capacity': 10,
    'paidCount': 0,
    'payingCount': 0,
    'tableRefs': <String>[],
    'unavailableTableRefs': ['b'],
  };

  testWidgets(
    'Friday tables keep cross-page choices and use the saved schedule',
    (t) async {
      final calls = <Map<String, dynamic>>[];
      const a = {'ref': 'a', 'name': 'A01', 'capacity': 6};
      const b = {'ref': 'b', 'name': 'B02', 'capacity': 8};
      const c = {'ref': 'c', 'name': 'C03', 'capacity': 4};
      await mount(
        t,
        FridaySchedulePage(
          storeRef: 'store',
          storeName: 'KING CLUB',
          call: (p) async {
            calls.add(p);
            final saved = p['action'] == 'configureFriday';
            return {
              'storeRef': 'store',
              'tables': saved
                  ? [a, b, c]
                  : p['tablePage'] == 1
                  ? [a, c]
                  : [a, b],
              'hasMoreTables': p['tablePage'] == null && !saved,
              'slots': [
                {
                  ...friday,
                  'canConfigure': 1,
                  'bookingUnavailable': !saved,
                  if (saved) 'tableRefs': ['a', 'c'],
                },
              ],
            };
          },
        ),
        size: const Size(320, 568),
      );
      expect(find.textContaining('周四 12:00'), findsOneWidget);
      expect(find.text('2027-01-01 20:00 – 01-02 02:00'), findsOneWidget);
      expect(find.text('确认开场'), findsNothing);
      await t.ensureVisible(find.text('选择桌台'));
      await t.tap(find.text('选择桌台'));
      await t.pumpAndSettle();
      expect(calls.single, {'action': 'friday', 'storeRef': 'store'});
      expect(
        t
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, 'B02'),
            )
            .onChanged,
        isNull,
      );
      await t.tap(find.text('A01'));
      await t.pump();
      final save = find.widgetWithText(FilledButton, '保存桌台');
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      await t.tap(find.text('加载更多桌台'));
      await t.pumpAndSettle();
      expect(calls.last, {
        'action': 'friday',
        'storeRef': 'store',
        'tablePage': 1,
      });
      expect(find.text('A01'), findsOneWidget);
      await t.tap(find.text('C03'));
      await t.pump();
      expect(t.getSize(save).height, 52);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(calls.length, 3);
      expect(calls.last, {
        'action': 'configureFriday',
        'partyRef': friday['partyRef'],
        'storeRef': 'store',
        'tableRefs': ['a', 'c'],
      });
      expect(find.text('A01 · C03'), findsOneWidget);
      expect(find.textContaining('桌台待定'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Friday cancellation requires a second tap and a confirmed refund result',
    (t) async {
      final calls = <Map<String, dynamic>>[];
      String? status;
      await mount(
        t,
        FridaySchedulePage(
          storeRef: 'store',
          storeName: 'KING CLUB',
          call: (p) async {
            calls.add(p);
            if (p['action'] == 'cancelFriday') status = 'refunding';
            return {
              'storeRef': 'store',
              'tables': [
                {'ref': 'a', 'name': 'A01', 'capacity': 10},
              ],
              'slots': [
                {
                  ...friday,
                  'tableRefs': ['a'],
                  'paidCount': 9,
                  'canConfirm': calls.length == 1,
                  'confirmed': calls.length > 1,
                  'canCancel': status == null,
                  'cancelStatus': status,
                },
              ],
            };
          },
        ),
      );
      expect(find.textContaining('不操作也照常开场'), findsOneWidget);
      expect(find.text('选择桌台'), findsNothing);
      await t.tap(find.text('确认开场'));
      await t.pumpAndSettle();
      expect(find.text('已确认开场'), findsOneWidget);
      await t.tap(find.text('取消本场'));
      await t.pumpAndSettle();
      await t.tap(find.text('保留场次'));
      await t.pumpAndSettle();
      expect(calls.length, 2);
      await t.tap(find.text('取消本场'));
      await t.pumpAndSettle();
      await t.tap(find.text('确认取消并退款'));
      await t.pumpAndSettle();
      expect(calls.map((q) => q['action']), [
        'friday',
        'confirmFriday',
        'cancelFriday',
      ]);
      expect(calls.last, {
        'storeRef': 'store',
        'partyRef': friday['partyRef'],
        'action': 'cancelFriday',
      });
      expect(find.text('已取消 · 退款处理中'), findsOneWidget);
      expect(find.text('已确认开场'), findsNothing);
      expect(find.textContaining('退回完成'), findsNothing);
      status = 'review';
      await t.tap(find.byIcon(Icons.refresh));
      await t.pumpAndSettle();
      expect(find.textContaining('退款需人工核对'), findsOneWidget);
      expect(find.text(friday['partyRef'] as String), findsOneWidget);
      expect(find.textContaining('退款处理中'), findsNothing);
      expect(find.text('取消本场'), findsNothing);
      status = 'refunded';
      await t.tap(find.byIcon(Icons.refresh));
      await t.pumpAndSettle();
      expect(find.text('已取消 · 退款及抵扣退回完成'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'one detail request, only unadmitted guests selectable, and mutation updates full page without refetch',
    (t) async {
      final calls = <Map<String, dynamic>>[];
      await mount(
        t,
        PartyAllocationDetailPage(
          storeRef: 'store',
          partyRef: 'party',
          call: (p) async {
            calls.add(p);
            return p['action'] == 'assign'
                ? {
                    ...detail(assigned: true),
                    'operation': {'requestId': p['requestId']},
                  }
                : detail();
          },
        ),
      );
      expect(calls.length, 1);
      final admitted = t.widget<CheckboxListTile>(
        find.byKey(
          const ValueKey('guest-00000000-0000-4000-8000-000000000003'),
        ),
      );
      expect(admitted.onChanged, isNull);
      await t.tap(
        find.byKey(
          const ValueKey('guest-00000000-0000-4000-8000-000000000002'),
        ),
      );
      await t.pump();
      await t.tap(find.byType(RadioListTile<String>));
      await t.pump();
      final button = find.widgetWithText(FilledButton, '确认安排');
      expect(t.getSize(button).height, 52);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(calls.map((v) => v['action']), ['detail', 'assign']);
      expect(calls.last['bookingRefs'], [
        '00000000-0000-4000-8000-000000000002',
      ]);
      expect(find.text('1 / 4 人'), findsOneWidget);
      expect(find.text('位置安排成功'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'uncertain action retries original request and selection without a false success',
    (t) async {
      final calls = <Map<String, dynamic>>[];
      await mount(
        t,
        PartyAllocationDetailPage(
          storeRef: 'store',
          partyRef: 'party',
          call: (p) async {
            calls.add(Map.of(p));
            if (p['action'] == 'assign') throw StateError('网络中断');
            return detail();
          },
        ),
      );
      await t.tap(find.byType(RadioListTile<String>));
      await t.pump();
      await t.tap(
        find.byKey(
          const ValueKey('guest-00000000-0000-4000-8000-000000000002'),
        ),
      );
      await t.pump();
      for (var i = 0; i < 2; i++) {
        await t.tap(find.widgetWithText(FilledButton, '确认安排'));
        await t.pumpAndSettle();
      }
      expect(calls.length, 3);
      expect(calls[1], calls[2]);
      expect(find.text('位置安排成功'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'small screen and larger text remain scrollable with full size action',
    (t) async {
      await mount(
        t,
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: PartyAllocationDetailPage(
            storeRef: 'store',
            partyRef: 'party',
            call: (_) async => detail(),
          ),
        ),
        size: const Size(320, 568),
      );
      expect(find.byType(ListView), findsOneWidget);
      expect(t.takeException(), isNull);
      expect(t.getSize(find.widgetWithText(FilledButton, '确认安排')).height, 52);
    },
  );
}
