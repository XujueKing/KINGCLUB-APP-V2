import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/core/design_system/king_localizations.dart';
import 'package:kingclub/src/core/design_system/king_theme.dart';
import 'package:kingclub/src/features/auth/domain/auth_repository.dart';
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
      expect(find.textContaining('1/30 桌'), findsOneWidget);
      final save = find.widgetWithText(FilledButton, '保存并开放预订');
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
      expect(find.text('已开放预订'), findsOneWidget);
      await t.ensureVisible(find.text('选择桌台'));
      await t.tap(find.text('选择桌台'));
      await t.pumpAndSettle();
      expect(find.text('保存桌台变更'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Friday package requires both the exact table count and enough seats',
    (t) async {
      final calls = <Map<String, dynamic>>[];
      await mount(
        t,
        FridaySchedulePage(
          storeRef: 'store',
          storeName: 'KING CLUB',
          call: (p) async {
            calls.add(p);
            return {
              'tables': [
                {'ref': 'a', 'name': 'A01', 'capacity': 10},
                {'ref': 'c', 'name': 'C03', 'capacity': 4},
                {'ref': 'd', 'name': 'D04', 'capacity': 3},
              ],
              'slots': [
                {
                  ...friday,
                  'canConfigure': true,
                  'offerUnavailable': 0,
                  'requiredTableCount': 2,
                  'bookingUnavailable': p['action'] == 'friday',
                  if (p['tableRefs'] != null) 'tableRefs': p['tableRefs'],
                },
              ],
            };
          },
        ),
        size: const Size(320, 568),
      );
      expect(find.text('套餐须选 2 桌'), findsOneWidget);
      await t.ensureVisible(find.text('选择桌台'));
      await t.tap(find.text('选择桌台'));
      await t.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, '保存并开放预订');
      Future<void> toggle(String name) async {
        await t.ensureVisible(find.text(name));
        await t.tap(find.text(name));
        await t.pump();
      }

      await toggle('A01');
      expect(find.textContaining('1/2 桌'), findsOneWidget);
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      await toggle('A01');
      await toggle('C03');
      await toggle('D04');
      expect(find.textContaining('7/10 座'), findsOneWidget);
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(
        t
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, 'A01'),
            )
            .onChanged,
        isNull,
      );
      await toggle('D04');
      await toggle('A01');
      await t.tap(save);
      await t.pumpAndSettle();
      expect(calls.last['tableRefs'], ['c', 'a']);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Friday retirement confirms the series reference and refreshes the schedule',
    (t) async {
      final calls = <Map<String, dynamic>>[];
      await mount(
        t,
        FridaySchedulePage(
          storeRef: 'store',
          storeName: 'KING CLUB',
          call: (p) async {
            calls.add(p);
            final retired = p['action'] == 'retireFriday';
            return {
              'storeRef': 'store',
              'retireTemplateRef': retired ? '' : 'series',
              'tables': [],
              'slots': [
                if (!retired) {...friday, 'offerUnavailable': 1},
              ],
            };
          },
        ),
        size: const Size(320, 640),
      );
      final end = find.text('结束失效系列');
      await t.ensureVisible(end);
      await t.tap(end);
      await t.pumpAndSettle();
      expect(find.textContaining('释放未使用的桌位'), findsOneWidget);
      expect(find.textContaining('已完成的订单和退款不受影响'), findsOneWidget);
      expect(find.textContaining('重新选择套餐和桌台'), findsOneWidget);
      await t.tap(find.text('保留系列'));
      await t.pumpAndSettle();
      expect(calls, hasLength(1));
      await t.tap(end);
      await t.pumpAndSettle();
      await t.tap(find.text('确认结束'));
      await t.pumpAndSettle();
      expect(calls, hasLength(2));
      expect(calls.last, {
        'storeRef': 'store',
        'partyRef': 'series',
        'action': 'retireFriday',
      });
      expect(end, findsNothing);
      expect(find.text('本店暂无周五排期'), findsOneWidget);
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
                  'offerUnavailable': 1,
                  'bookingUnavailable': true,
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
      expect(find.textContaining('核对套餐和发布身份'), findsOneWidget);
      expect(find.text('结束失效系列'), findsNothing);
      expect(find.textContaining('桌台待定'), findsNothing);
      expect(find.text('选择桌台'), findsNothing);
      await t.ensureVisible(find.text('确认开场'));
      await t.tap(find.text('确认开场'));
      await t.pumpAndSettle();
      expect(find.text('已确认开场'), findsOneWidget);
      await t.ensureVisible(find.text('取消本场'));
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
      expect(find.textContaining('核对套餐和发布身份'), findsNothing);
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

  const emptyParty = {
    'ref': 'party',
    'theme': '周末AA邀请',
    'startsAt': '2027-01-23T12:00:00.000Z',
    'endsAt': '2027-01-23T17:00:00.000Z',
    'tableCount': 1,
    'paidCount': 0,
    'canAssign': 1,
    'canCancelParty': 1,
  };
  testWidgets(
    'empty party cancellation confirms date and refreshes the merchant list after a matching receipt',
    (t) async {
      final calls = <Map<String, dynamic>>[];
      var cancelled = false;
      await mount(
        t,
        PartyAllocationPage(
          storeRef: 'store',
          call: (p) async {
            calls.add(p);
            if (p['action'] == 'workspace') {
              return {
                'items': [if (!cancelled) emptyParty],
              };
            }
            if (p['action'] == 'detail') {
              return {...detail(), 'party': emptyParty, 'members': []};
            }
            cancelled = true;
            return {
              'storeRef': 'store',
              'partyRef': 'party',
              'cancelled': true,
            };
          },
        ),
        size: const Size(320, 568),
      );
      await t.tap(find.text('查看分座'));
      await t.pumpAndSettle();
      await t.tap(find.text('取消活动'));
      await t.pumpAndSettle();
      final explanation = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('释放全部预留桌位'),
      );
      expect(
        t.widget<Text>(explanation).data,
        allOf(contains('周末AA邀请'), contains('2027-01-23'), contains('待付款')),
      );
      await t.tap(find.text('保留活动'));
      await t.pumpAndSettle();
      expect(calls, hasLength(2));
      await t.tap(find.text('取消活动'));
      await t.pumpAndSettle();
      await t.tap(find.text('确认取消'));
      await t.pumpAndSettle();
      expect(calls[2], {
        'action': 'cancelParty',
        'storeRef': 'store',
        'partyRef': 'party',
      });
      expect(calls.map((p) => p['action']), [
        'workspace',
        'detail',
        'cancelParty',
        'workspace',
      ]);
      expect(find.text('暂无可安排的商家活动'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'paid cancellation has its own confirmation and keeps manual assignment',
    (t) async {
      final calls = <Map<String, dynamic>>[];
      final paidParty = {
        ...emptyParty,
        'paidCount': 1,
        'canCancelParty': 0,
        'canCancelPaidParty': true,
      };
      await mount(
        t,
        PartyAllocationPage(
          storeRef: 'store',
          call: (p) async {
            calls.add(p);
            if (p['action'] == 'workspace') {
              return {
                'items': [if (calls.length == 1) paidParty],
              };
            }
            if (p['action'] == 'detail') {
              return {
                ...detail(),
                'party': paidParty,
                'members': [(detail()['members'] as List).first],
              };
            }
            return {
              'storeRef': 'store',
              'partyRef': 'party',
              'cancelled': true,
            };
          },
        ),
        size: const Size(320, 568),
      );
      await t.tap(find.text('查看分座'));
      await t.pumpAndSettle();
      expect(find.text('确认安排'), findsOneWidget);
      expect(find.byType(RadioListTile<String>), findsOneWidget);
      expect(find.text('取消活动'), findsNothing);
      await t.tap(find.text('取消活动并退款'));
      await t.pumpAndSettle();
      expect(calls, hasLength(2));
      expect(find.textContaining('实付全额原路退回'), findsOneWidget);
      expect(find.textContaining('优惠券和金币'), findsOneWidget);
      expect(find.textContaining('无需额外赔付'), findsOneWidget);
      await t.tap(find.text('确认取消'));
      await t.pumpAndSettle();
      expect(calls[2], {
        'action': 'cancelPaidParty',
        'storeRef': 'store',
        'partyRef': 'party',
      });
      expect(find.text('暂无可安排的商家活动'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'missing confirmation or a payment conflict never dismisses the party',
    (t) async {
      var attempts = 0;
      await mount(
        t,
        PartyAllocationDetailPage(
          storeRef: 'store',
          partyRef: 'party',
          call: (p) async {
            if (p['action'] == 'detail') {
              return {...detail(), 'party': emptyParty, 'members': []};
            }
            if (++attempts == 1) {
              return {
                'storeRef': 'store',
                'partyRef': 'other',
                'cancelled': true,
              };
            }
            throw const AuthFailure(
              'PARTY_ALLOCATION_CANCEL_PAYING',
              '有报名正在付款，请先核对付款结果',
            );
          },
        ),
      );
      for (final reason in ['取消结果尚未确认', '有报名正在付款']) {
        await t.tap(find.text('取消活动'));
        await t.pumpAndSettle();
        await t.tap(find.text('确认取消'));
        await t.pumpAndSettle();
        expect(find.textContaining(reason), findsOneWidget);
        expect(find.text('周末AA邀请'), findsOneWidget);
        expect(find.text('活动已取消'), findsNothing);
      }
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('自动分桌显示北京时间和补位说明，商家不能手动安排', (t) async {
    await mount(
      t,
      PartyAllocationDetailPage(
        storeRef: 'store',
        partyRef: 'party',
        call: (p) async {
          expect(p['action'], 'detail');
          return {
            ...detail(),
            'party': {
              'ref': 'party',
              'theme': '每日活动',
              'startsAt': '2027-01-01T12:00:00.000Z',
              'autoSeatHours': 24,
              'canAssign': true,
            },
          };
        },
      ),
    );
    expect(find.textContaining('2026-12-31 20:00（北京时间）自动分桌'), findsOneWidget);
    expect(find.byType(RadioListTile<String>), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.text('确认安排'), findsNothing);
    expect(find.text('查看活动详情'), findsOneWidget);
  });
  testWidgets('read-only seating refreshes after reviewing the activity', (
    t,
  ) async {
    var reviewed = false;
    await mount(
      t,
      PartyAllocationDetailPage(
        storeRef: 'store',
        partyRef: 'party',
        call: (p) async {
          expect(p['action'], 'detail');
          return {
            ...detail(assigned: reviewed),
            'party': {'ref': 'party', 'theme': '周末AA邀请', 'canAssign': 0},
          };
        },
        openActivity: (context, ref) async {
          expect(ref, 'party');
          reviewed = true;
        },
      ),
    );
    expect(find.textContaining('可在活动详情中审核'), findsOneWidget);
    expect(find.byType(RadioListTile<String>), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.text('确认安排'), findsNothing);
    expect(find.text('待分座'), findsOneWidget);
    await t.tap(find.text('查看活动详情'));
    await t.pumpAndSettle();
    expect(find.text('待分座'), findsNothing);
    expect(find.text('V1 · 已入场'), findsOneWidget);
    expect(find.text('V1'), findsNWidgets(2));
  });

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
      expect(find.text('取消活动'), findsNothing);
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
