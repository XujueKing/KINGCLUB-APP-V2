import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/core/design_system/king_localizations.dart';
import 'package:kingclub/src/core/design_system/king_switch.dart';
import 'package:kingclub/src/core/design_system/king_theme.dart';
import 'package:kingclub/src/features/auth/domain/auth_repository.dart';
import 'package:kingclub/src/features/partners/data/store_party_settings.dart';
import 'package:kingclub/src/features/partners/presentation/admission_staff_page.dart';

Widget staffPage(StorePartySettingsCall call) => MaterialApp(
  locale: kingSupportedLocales.first,
  supportedLocales: kingSupportedLocales,
  localizationsDelegates: kingLocalizationDelegates,
  theme: KingTheme.dark,
  home: AdmissionStaffPage(storeRef: 'shop', storeName: '湖南工大店', call: call),
);

void main() {
  testWidgets('按店翻页，取消不写，确认后使用员工最新版本开通和撤销', (tester) async {
    final calls = <Map<String, dynamic>>[];
    const employee = 'E00000000002';
    await tester.pumpWidget(
      staffPage((id, input) async {
        expect(id, 'K261005002014');
        calls.add(input);
        if (input['action'] == 'setAdmission') {
          return {
            'storeRef': 'shop',
            'employeeRef': employee,
            'revision': calls.length + 2,
            'canAdmit': input['canAdmit'],
          };
        }
        final first = input['after'] == null;
        return {
          'storeRef': 'shop',
          'items': [
            {
              'employeeRef': first ? 'E00000000001' : employee,
              'displayName': first ? '小陈' : '小王',
              'canAdmit': first,
              'revision': 4,
            },
          ],
          'next': first ? 'E00000000001' : null,
        };
      }),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('加载更多'));
    await tester.pumpAndSettle();
    expect(calls.last, {
      'action': 'admissionStaff',
      'storeRef': 'shop',
      'after': 'E00000000001',
    });
    expect(find.text('小陈'), findsOneWidget);
    final toggle = find.byType(KingSwitch).last;
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.textContaining('湖南工大店\n小王 · $employee'), findsOneWidget);
    expect(find.textContaining('重新登录收银端'), findsWidgets);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(calls, hasLength(2));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认开通'));
    await tester.pumpAndSettle();
    expect(calls.last, {
      'action': 'setAdmission',
      'storeRef': 'shop',
      'employeeRef': employee,
      'expectedRevision': 4,
      'canAdmit': true,
    });
    expect(tester.widget<KingSwitch>(toggle).value, isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认撤销'));
    await tester.pumpAndSettle();
    expect(calls.last['expectedRevision'], 5);
    expect(calls.last['canAdmit'], isFalse);
    expect(tester.widget<KingSwitch>(toggle).value, isFalse);
  });

  testWidgets('官方身份不足不显示员工或授权开关', (tester) async {
    await tester.pumpWidget(
      staffPage((id, input) async {
        throw const AuthFailure('TOGETHER_OFFICIAL_FORBIDDEN', 'forbidden');
      }),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('官方账号'), findsOneWidget);
    expect(find.byType(KingSwitch), findsNothing);
  });
}
