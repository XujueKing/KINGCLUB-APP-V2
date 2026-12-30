import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/core/design_system/king_localizations.dart';
import 'package:kingclub/src/core/design_system/king_switch.dart';
import 'package:kingclub/src/core/design_system/king_theme.dart';
import 'package:kingclub/src/features/auth/domain/auth_repository.dart';
import 'package:kingclub/src/features/partners/data/store_party_settings.dart';
import 'package:kingclub/src/features/partners/presentation/store_party_settings_page.dart';

Widget settings(StorePartySettingsCall call) => MaterialApp(
  locale: kingSupportedLocales.first,
  supportedLocales: kingSupportedLocales,
  localizationsDelegates: kingLocalizationDelegates,
  theme: KingTheme.dark,
  home: StorePartySettingsPage(
    storeRef: 'store-b',
    storeName: '湖南工大店',
    call: call,
  ),
);

void main() {
  testWidgets('先读取本店原值，变更时携带服务端版本，冲突后只重新读取', (tester) async {
    final calls = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      settings((id, params) async {
        expect(id, 'K261005002014');
        calls.add(params);
        if (calls.length == 3) {
          throw const AuthFailure('STORE_PARTY_SETTINGS_CHANGED', 'conflict');
        }
        return {
          'storeRef': 'store-b',
          'revision': calls.length + 6,
          'personalPartyEnabled': calls.length != 2,
        };
      }),
    );
    await tester.pumpAndSettle();
    final toggle = find.byType(KingSwitch);
    expect(find.text('湖南工大店'), findsOneWidget);
    expect(find.textContaining('配置并上架'), findsOneWidget);
    expect(tester.widget<KingSwitch>(toggle).value, isTrue);
    expect(calls, [
      {'action': 'read', 'storeRef': 'store-b'},
    ]);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(calls.last, {
      'action': 'save',
      'storeRef': 'store-b',
      'personalPartyEnabled': false,
      'expectedRevision': 7,
    });
    expect(tester.widget<KingSwitch>(toggle).value, isFalse);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(calls.last['expectedRevision'], 8);
    expect(toggle, findsNothing);
    expect(find.textContaining('设置已被修改'), findsOneWidget);
    await tester.tap(find.text('重新读取'));
    await tester.pumpAndSettle();
    expect(calls.last, {'action': 'read', 'storeRef': 'store-b'});
    expect(tester.widget<KingSwitch>(toggle).value, isTrue);
  });

  testWidgets('缺少官方账号授权时不显示可操作开关', (tester) async {
    await tester.pumpWidget(
      settings((id, params) async {
        throw const AuthFailure('TOGETHER_OFFICIAL_FORBIDDEN', 'forbidden');
      }),
    );
    await tester.pumpAndSettle();
    expect(find.byType(KingSwitch), findsNothing);
    expect(find.textContaining('官方账号'), findsOneWidget);
  });
}
