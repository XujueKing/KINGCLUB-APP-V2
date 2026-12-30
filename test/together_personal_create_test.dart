import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoDatePicker;

import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/core/design_system/king_switch.dart';
import 'package:kingclub/src/core/design_system/king_theme.dart';
import 'package:kingclub/src/features/club/data/together_store.dart';
import 'package:kingclub/src/features/club/data/together_party_draft.dart';
import 'package:kingclub/src/features/club/presentation/reservation_components.dart';
import 'package:kingclub/src/features/club/presentation/together_party_create_page.dart';
import 'package:kingclub/src/features/club/presentation/together_store_picker_page.dart';

class _Stores implements TogetherStoreRepository {
  _Stores({this.multi = false});
  final bool multi;
  @override
  Future<List<TogetherStore>> list({required String cityCode}) async => [
    for (final id in ['A', 'B', 'disabled'])
      TogetherStore(
        ref: id,
        name: 'Test store $id',
        cityCode: cityCode,
        address: 'Test address',
        personalPartyEnabled: id != 'disabled',
      ),
    const TogetherStore(
      ref: 'other',
      name: 'Other city',
      cityCode: 'other',
      address: '',
      personalPartyEnabled: true,
    ),
  ];
  @override
  Future<List<TogetherTable>> tables({required String storeRef}) async => [
    TogetherTable(
      ref: '$storeRef-table',
      storeRef: storeRef,
      name: 'V1',
      maximumSeats: 4,
    ),
    if (multi)
      TogetherTable(
        ref: '$storeRef-table-2',
        storeRef: storeRef,
        name: 'V2',
        maximumSeats: 6,
      ),
  ];
}

Future<void> mount(
  WidgetTester t, {
  Size size = const Size(390, 844),
  bool merchant = false,
  DateTimeRange? contract,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
  final visualFont =
      merchant && const bool.fromEnvironment('SAVE_PERSONAL_PREVIEW');
  if (visualFont) {
    await t.runAsync(() async {
      final loader = FontLoader('VisualChinese');
      loader.addFont(
        Future.value(
          ByteData.sublistView(
            await File('C:/Windows/Fonts/msyh.ttc').readAsBytes(),
          ),
        ),
      );
      await loader.load();
      final icons = FontLoader('MaterialIcons');
      icons.addFont(
        Future.value(
          ByteData.sublistView(
            await File(
              'D:/SDK/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
            ).readAsBytes(),
          ),
        ),
      );
      await icons.load();
    });
  }
  await t.pumpWidget(
    MaterialApp(
      theme: merchant
          ? KingTheme.dark.copyWith(
              textTheme: visualFont
                  ? KingTheme.dark.textTheme.apply(fontFamily: 'VisualChinese')
                  : KingTheme.dark.textTheme,
              filledButtonTheme: visualFont
                  ? FilledButtonThemeData(
                      style: KingTheme.dark.filledButtonTheme.style?.copyWith(
                        textStyle: const WidgetStatePropertyAll(
                          TextStyle(
                            fontFamily: 'VisualChinese',
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                  : KingTheme.dark.filledButtonTheme,
            )
          : null,
      builder: (_, child) =>
          RepaintBoundary(key: const ValueKey('capture'), child: child!),
      home: TogetherPartyCreatePage(
        personal: !merchant,
        publisherType: contract != null
            ? 'collaborator'
            : merchant
            ? 'official'
            : null,
        contractRef: contract == null ? null : 'contract',
        contractStartsAt: contract?.start.toUtc(),
        contractEndsAt: contract?.end.toUtc(),
        initialTable: contract == null
            ? null
            : const TogetherTable(
                ref: 'A-table',
                storeRef: 'A',
                name: 'V1',
                maximumSeats: 4,
              ),
        initialStore: merchant
            ? const TogetherStore(
                ref: 'A',
                name: 'Test store A',
                cityCode: '430200',
                address: 'Test address',
              )
            : null,
        cityCode: '430200',
        cityName: 'Test city',
        onBack: () {},
        stores: _Stores(multi: merchant),
        loadLibrary: () async => [],
        uploadArtwork: () async => null,
        loadPackages: (store) async => [
          TogetherPackage(
            ref: '$store-package',
            storeRef: store,
            name: 'Test package',
            baseTotalMinor: 100000,
          ),
        ],
        onReview: (_) async => fail('Incomplete form must not submit'),
      ),
    ),
  );
}

Future<void> tap(WidgetTester t, String text) async {
  await t.ensureVisible(find.text(text).first);
  await t.tap(find.text(text).first);
  await t.pumpAndSettle();
}

Future<void> enter(WidgetTester t, String label, String text) async {
  final field = find.widgetWithText(TextField, label);
  await t.ensureVisible(field);
  await t.enterText(field, text);
}

void main() {
  testWidgets(
    'signed booth picker stays within the contract down to the minute',
    (t) async {
      final start = DateTime(DateTime.now().year + 2, 1, 2, 21, 15);
      final end = start.add(const Duration(minutes: 90));
      await mount(
        t,
        merchant: true,
        contract: DateTimeRange(start: start, end: end),
      );
      await tap(t, '下一步');
      await tap(t, 'AA组局');
      await enter(t, '活动主题', 'Test activity');
      await enter(t, '欢迎语', 'Test welcome');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, '下一步');
      expect(find.text(reservationDate(start)), findsOneWidget);
      expect(find.byType(KingSwitch), findsNothing);
      await tap(t, reservationDate(end));
      await tap(t, 'OK');
      final picker = t.widget<CupertinoDatePicker>(
        find.byType(CupertinoDatePicker),
      );
      expect(picker.minimumDate, start.add(const Duration(minutes: 1)));
      expect(picker.maximumDate, end);
      await tap(t, '确定');
      expect(find.text(reservationDate(end)), findsOneWidget);
    },
  );

  testWidgets(
    'daily is independent of Friday availability and excluded from host treat',
    (t) async {
      await mount(t, merchant: true);
      await tap(t, '下一步');
      await tap(t, '男A女免');
      await enter(t, '活动主题', 'Test merchant activity');
      await enter(t, '欢迎语', 'Test welcome');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, '下一步');
      expect(find.text('Every Friday'), findsNothing);
      await tap(t, 'Daily');
      expect(find.text('2 days · 2 sessions'), findsOneWidget);
      final autoSeat = find.byType(KingSwitch);
      expect(t.widget<KingSwitch>(autoSeat).value, isFalse);
      await t.ensureVisible(autoSeat);
      await t.pumpAndSettle();
      await t.tap(autoSeat.hitTestable());
      await t.pumpAndSettle();
      expect(find.text('24 h'), findsOneWidget);
      await t.tap(autoSeat.hitTestable());
      await t.pumpAndSettle();
      expect(find.text('24 h'), findsNothing);
      await tap(t, '上一步');
      await tap(t, '我请客');
      await tap(t, '下一步');
      expect(find.text('Daily'), findsNothing);
      expect(find.text('2 days · 2 sessions'), findsNothing);
      await tap(t, '上一步');
      await tap(t, 'AA组局');
      await tap(t, '下一步');
      expect(find.text('Daily'), findsOneWidget);
      expect(find.text('2 days · 2 sessions'), findsNothing);
    },
  );

  testWidgets(
    'merchant selects several reserved tables and sees per-table package total',
    (t) async {
      await mount(t, merchant: true);
      await tap(t, '下一步');
      await tap(t, 'AA组局');
      await enter(t, '活动主题', 'Test merchant activity');
      await enter(t, '欢迎语', 'Test welcome');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, '下一步');
      await tap(t, '请选择');
      await tap(t, 'V1');
      await tap(t, 'V2');
      expect(find.text('确定 · 2 桌'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('pool-confirm')));
      await t.pumpAndSettle();
      expect(find.text('V1、V2'), findsOneWidget);
      await tap(t, '请选择');
      await tap(t, 'Test package');
      expect(find.text('¥1,000.00 × 2 桌'), findsOneWidget);
      expect(find.text('¥2,000.00'), findsOneWidget);
      await capture(t, 'merchant-multi-table');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('required step one fields and enabled store filtering', (
    t,
  ) async {
    await mount(t);
    await capture(t, 'personal-step-one');
    await tap(t, '下一步');
    expect(find.text('请选择允许组局的商家').hitTestable(), findsOneWidget);
    await tap(t, '选择店铺');
    expect(find.byType(TogetherStorePickerPage), findsOneWidget);
    await capture(t, 'personal-stores');
    expect(find.text('Test store disabled'), findsNothing);
    expect(find.text('Other city'), findsNothing);
    await tap(t, 'Test store A');
    await capture(t, 'personal-step-one');
    await tap(t, '下一步');
    expect(find.text('2 / 5'), findsOneWidget);
    await tap(t, '下一步');
    expect(find.text('请选择组局方案或自定义').hitTestable(), findsOneWidget);
    await tap(t, 'AA组局');
    await capture(t, 'personal-step-one');
    await tap(t, '下一步');
    expect(find.text('请输入活动主题').hitTestable(), findsOneWidget);
    await enter(t, '活动主题', 'Test theme');
    await capture(t, 'personal-step-one');
    await tap(t, '下一步');
    expect(find.text('请输入欢迎语').hitTestable(), findsOneWidget);
    expect(find.text('2 / 5'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('back preserves text and store change clears table and package', (
    t,
  ) async {
    await mount(t);
    await tap(t, '选择店铺');
    await tap(t, 'Test store A');
    await tap(t, '下一步');
    await tap(t, 'AA组局');
    await enter(t, '活动主题', 'Test theme');
    await enter(t, '欢迎语', 'Test welcome');
    await capture(t, 'personal-step-one');
    await tap(t, '下一步');
    expect(find.text('3 / 5'), findsOneWidget);
    await tap(t, '请选择');
    await tap(t, 'V1');
    final seats = find.ancestor(
      of: find.text('4 人'),
      matching: find.byType(TextButton),
    );
    expect(t.getRect(seats).right, closeTo(362, .1));
    await tap(t, '请选择');
    await tap(t, 'Test package');
    await tap(t, '上一步');
    final theme = find.widgetWithText(TextField, '活动主题');
    await t.ensureVisible(theme);
    expect(t.widget<TextField>(theme).controller!.text, 'Test theme');
    expect(
      t
          .widget<TextField>(find.widgetWithText(TextField, '欢迎语'))
          .controller!
          .text,
      'Test welcome',
    );
    await tap(t, '上一步');
    await tap(t, 'Test store A');
    await tap(t, 'Test store B');
    await capture(t, 'personal-step-one');
    await tap(t, '下一步');
    await tap(t, '下一步');
    expect(find.text('V1'), findsNothing);
    expect(find.text('Test package'), findsNothing);
    expect(find.text('请选择'), findsNWidgets(2));
    expect(t.takeException(), isNull);
  });
  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    testWidgets('first two steps fit without scrolling at $size', (t) async {
      await mount(t, size: size);
      expect(find.widgetWithText(TextField, '活动主题'), findsNothing);
      expect(find.text('AA组局'), findsNothing);
      expect(
        t
            .state<ScrollableState>(find.byType(Scrollable))
            .position
            .maxScrollExtent,
        0,
      );
      expect(find.text('创建派对'), findsNothing);
      expect(find.byTooltip('返回'), findsNothing);
      expect(find.byTooltip('关闭'), findsOneWidget);
      expect(
        t.getTopLeft(find.byKey(const ValueKey('personal-step-title'))),
        const Offset(18, 34),
      );
      expect(t.getCenter(find.text('Test city')).dx, size.width / 2);
      expect(t.getCenter(find.text('选择店铺')).dx, size.width / 2);
      await tap(t, '选择店铺');
      await tap(t, 'Test store A');
      await tap(t, '下一步');
      expect(find.text('2 / 5'), findsOneWidget);
      expect(find.text('Test store A'), findsNothing);
      for (final label in [
        '活动主题',
        '欢迎语',
        'AA组局',
        '男A女免',
        '我请客',
        '自定义',
        '下一步',
      ]) {
        expect(
          (label == '活动主题' || label == '欢迎语'
                  ? find.widgetWithText(TextField, label)
                  : find.text(label))
              .hitTestable(),
          findsOneWidget,
        );
      }
      final scroll = find
          .descendant(
            of: find.byKey(const ValueKey('personal-party-step-1')),
            matching: find.byType(Scrollable),
          )
          .first;
      expect(t.state<ScrollableState>(scroll).position.maxScrollExtent, 0);
      expect(t.takeException(), isNull);
      await enter(t, '欢迎语', 'Welcome');
      t.view.viewInsets = const FakeViewPadding(bottom: 250);
      addTearDown(t.view.resetViewInsets);
      await t.pumpAndSettle();
      expect(find.text('下一步').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}

Future<void> capture(WidgetTester t, String name) async {
  if (!const bool.fromEnvironment('SAVE_PERSONAL_PREVIEW')) return;
  await t.pumpAndSettle();
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('capture')),
  );
  final image = (await t.runAsync(() => boundary.toImage()))!;
  final bytes = await t.runAsync(
    () => image.toByteData(format: ui.ImageByteFormat.png),
  );
  await t.runAsync(() async {
    final directory = Directory('build/personal-wizard-test-preview');
    await directory.create(recursive: true);
    await File('${directory.path}/$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
  });
  image.dispose();
}
