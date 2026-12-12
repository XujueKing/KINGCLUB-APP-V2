import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/core/design_system/king_localizations.dart';
import 'package:kingclub/src/core/design_system/king_theme.dart';
import 'package:kingclub/src/features/club/data/friday_invitation_review_bookings.dart';
import 'package:kingclub/src/features/club/data/together_feed.dart';
import 'package:kingclub/src/features/club/data/together_activity_invite.dart';
import 'package:kingclub/src/features/club/presentation/together_activity_content.dart';
import 'package:kingclub/src/features/club/data/together_play.dart';
import 'package:kingclub/src/features/club/data/together_read_history.dart';
import 'package:kingclub/src/features/club/presentation/member_activity_records_page.dart';
import 'package:kingclub/src/features/club/presentation/together_today_page.dart';
import 'package:kingclub/src/features/club/presentation/together_activity_page.dart';
import 'package:kingclub/src/features/club/presentation/together_artwork_contrast.dart';
import 'package:kingclub/src/features/club/presentation/together_invitation_review.dart';
import 'package:kingclub/src/features/club/presentation/together_play_page.dart';
import 'package:kingclub/src/features/club/presentation/together_activity_action.dart';
import 'package:kingclub/src/features/club/presentation/together_seat_cards.dart';
import 'package:kingclub/src/features/commerce/presentation/member_orders_page.dart';

import 'together_play_test.dart' as old;

class Feed implements TogetherPlayRepository, TogetherFeedRepository {
  final calls = <TogetherFeedView>[];
  final filters = <String?>[];
  bool failDetail = false;
  bool includeOther = false;
  bool compact = false;
  bool ended = false;
  String? cardPublisher;
  int detailCalls = 0;
  @override
  Future<TogetherFeedPage> feed({
    required TogetherFeedView view,
    String? cityCode,
    String? storeRef,
    DateTime? date,
    String? after,
  }) async {
    calls.add(view);
    filters.add(storeRef);
    return TogetherFeedPage([
      old.fixture(
        ref: 'future',
        day: 30,
        merchantHost: false,
        state: ended ? TogetherJoinState.closed : TogetherJoinState.available,
        cardLayout: compact ? 'compact' : 'editorial',
        cardPublisher: cardPublisher,
      ),
      if (includeOther) old.fixture(ref: 'other', day: 30, merchantHost: false),
    ], null);
  }

  @override
  Future<TogetherParty> detail(String ref) async {
    detailCalls++;
    if (failDetail) throw StateError('offline');
    return old.fixture(
      ref: ref,
      day: 30,
      merchantHost: false,
      state: ended ? TogetherJoinState.closed : TogetherJoinState.available,
      cardLayout: compact ? 'compact' : 'editorial',
      cardPublisher: cardPublisher,
    );
  }

  @override
  Future<List<TogetherParty>> list({
    required String cityCode,
    required DateTime date,
  }) => throw StateError('daily path must stay unused');
}

class BookingFeed implements TogetherFeedRepository {
  final views = <TogetherFeedView>[];

  @override
  Future<TogetherFeedPage> feed({
    required TogetherFeedView view,
    String? cityCode,
    String? storeRef,
    DateTime? date,
    String? after,
  }) async {
    views.add(view);
    return TogetherFeedPage([
      for (final item in [
        ('paid-booking', 'Paid event', 'paid', 9900),
        ('free-booking', 'Free event', 'paid', 0),
        ('pending-booking', 'Unpaid event', 'pending', 9900),
        ('refunded-booking', 'Refunded event', 'refunded', 9900),
      ])
        old.fixture(
          ref: item.$1,
          theme: item.$2,
          bookingRef: item.$1,
          bookingStatus: item.$3,
          bookingPayableMinor: item.$4,
          posterUrl: 'assets/legacy/home/legacy_poster_party.webp',
        ),
    ], null);
  }
}

Future<void> mount(
  WidgetTester tester,
  Feed repo, {
  Future<void> Function(TogetherParty)? join,
}) async {
  await tester.binding.setSurfaceSize(const Size(402, 874));
  await tester.pumpWidget(
    MaterialApp(
      theme: KingTheme.dark,
      locale: kingSupportedLocales.first,
      supportedLocales: kingSupportedLocales,
      localizationsDelegates: kingLocalizationDelegates,
      home: TogetherTodayPage(
        repository: repo,
        stores: old.Stores(),
        cityCode: '430200',
        cityName: '株洲市',
        account: 'member-test',
        readHistory: TogetherReadHistory('member-test'),
        onHome: () {},
        onSelectCity: () {},
        onAdmission: (_) async {},
        onJoin: join ?? (_) async {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('theme activities share the layout with their own content', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final (ref, theme, intro, rules, member) in [
      ('music', '周五卡颜音乐局', '现场乐队与点歌', '请在演出开始前签到', '音乐局会员'),
      ('halloween', '万圣节交友奇遇夜', '装扮巡游与互动游戏', '可以穿主题装扮入场', '万圣节会员'),
    ]) {
      final party = old.fixture(
        ref: ref,
        theme: theme,
        description: intro,
        rules: rules,
        state: TogetherJoinState.joined,
        participants: [TogetherParticipant(name: member)],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: KingTheme.dark,
          home: TogetherActivityPage(
            key: ValueKey(ref),
            party: party,
            repository: Feed(),
            onJoin: (_) async {},
            onAdmission: (_) async {},
            onViewed: () {},
            initialReadComplete: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('活动介绍'), findsOneWidget);
      expect(find.text(intro), findsNWidgets(2));
      expect(find.text('参加须知'), findsOneWidget);
      expect(find.text(rules), findsOneWidget);
      expect(find.text('星期五 10月2日'), findsNWidgets(2));
      expect(find.text('已报名'), findsOneWidget);
      expect(find.bySemanticsLabel(member), findsOneWidget);
      expect(find.text('配桌规则'), findsNothing);
      expect(find.bySemanticsLabel('邀请新成员'), findsOneWidget);
    }
    final invite = find.bySemanticsLabel('邀请新成员');
    await tester.ensureVisible(invite);
    await tester.tap(invite);
    await tester.pumpAndSettle();
    for (final label in ['Kingclub好友', '微信好友', '朋友圈', '复制链接', '意见反馈', '更多']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets(
    'shared card crops the top of the activity cover and keeps two single-line fields',
    (tester) async {
      const cover = 'assets/legacy/home/legacy_poster_handsome.webp';
      final party = old.fixture(
        theme: '99元周五卡颜派对',
        storeName: 'KINGCLUB 湖南工大店',
        posterUrl: 'assets/legacy/home/legacy_poster_party.webp',
        posterUrls: [cover],
      );
      final invite = TogetherActivityInvite.fromParty(party);
      expect(invite.artwork, party.detailPosters.first);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 168,
                child: TogetherActivityInviteCard(invitation: invite),
              ),
            ),
          ),
        ),
      );
      final time = tester.widget<Text>(find.text('10月2日 21:00–次日02:00'));
      final address = tester.widget<Text>(find.text('KINGCLUB湖南工大店'));
      expect(time.maxLines, 1);
      expect(address.maxLines, 1);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              widget.alignment == Alignment.topCenter &&
              (widget.image as AssetImage).assetName == cover,
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'activity reservations and consumption use member bookings only',
    (tester) async {
      final repository = BookingFeed();
      Future<void> mountRecords(bool consumption) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MemberActivityRecords(
                key: ValueKey(consumption),
                consumptionOnly: consumption,
                repository: repository,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mountRecords(false);
      expect(find.text('Paid event'), findsOneWidget);
      expect(find.text('Free event'), findsOneWidget);
      expect(find.text('Unpaid event'), findsNothing);
      await tester.tap(find.text('Paid event'));
      await tester.pumpAndSettle();
      final poster = find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/legacy/home/legacy_poster_party.webp',
      );
      expect(tester.getSize(poster), const Size.square(76));
      final cover = tester.widget<Image>(poster);
      expect(cover.fit, BoxFit.cover);
      expect(cover.alignment, Alignment.topCenter);
      expect(find.text('paid-booking'), findsOneWidget);
      Navigator.of(tester.element(find.text('paid-booking'))).pop();
      await tester.pumpAndSettle();

      await mountRecords(true);
      expect(find.text('Paid event'), findsOneWidget);
      expect(find.text('Refunded event'), findsOneWidget);
      expect(find.text('Free event'), findsNothing);
      expect(find.text('Unpaid event'), findsOneWidget);
      expect(repository.views, List.filled(2, TogetherFeedView.purchases));
    },
  );

  testWidgets('Friday review keeps its layout and changes the weekly roster', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    FlutterSecureStorage.setMockInitialValues({
      'kingclub.auth.session':
          '{"account":{"userAccount":"friday-review-test"}}',
    });
    addTearDown(() => FlutterSecureStorage.setMockInitialValues({}));
    final party = old.fixture(theme: '99元周五卡颜派对');
    await tester.pumpWidget(
      MaterialApp(
        theme: KingTheme.dark,
        home: TogetherActivityPage(
          party: party,
          repository: Feed(),
          onJoin: (_) async {},
          onAdmission: (_) async {},
          onViewed: () {},
          initialReadComplete: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('活动报名'), findsOneWidget);
    expect(find.text('活动介绍'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(party.description).last).dy,
      greaterThan(tester.getTopLeft(find.text('活动介绍')).dy),
    );
    expect(find.text('参加须知'), findsOneWidget);
    expect(find.text(party.rules), findsOneWidget);
    expect(find.text('配桌规则'), findsOneWidget);
    expect(find.text('活动流程演示'), findsNothing);
    expect(find.text('已报名'), findsOneWidget);
    expect(find.text('我的卡座'), findsNothing);
    final card = find.byKey(const ValueKey('together-review-carousel'));
    final firstRoster = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == '阿辰',
    );
    final secondRoster = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == '远山',
    );
    final myAvatar = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == '我的报名头像',
    );
    expect(find.text('星期五 12月4日'), findsOneWidget);
    expect(myAvatar, findsOneWidget);
    expect(firstRoster, findsOneWidget);
    expect(secondRoster, findsNothing);
    await tester.drag(card, const Offset(-220, 0));
    await tester.pumpAndSettle();
    expect(find.text('星期五 12月11日'), findsOneWidget);
    expect(find.text('活动报名'), findsOneWidget);
    expect(find.text('38 人已报名'), findsOneWidget);
    expect(find.text('报名'), findsOneWidget);
    expect(myAvatar, findsNothing);
    expect(firstRoster, findsNothing);
    expect(secondRoster, findsOneWidget);
    await tester.tap(find.text('报名'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.text('已报名'), findsOneWidget);
    expect(find.text('39 人已报名'), findsOneWidget);
    expect(myAvatar, findsOneWidget);
    expect(secondRoster, findsOneWidget);
    expect(find.text('我的卡座'), findsNothing);
    await tester.drag(card, const Offset(220, 0));
    await tester.pumpAndSettle();
    expect(find.text('星期五 12月4日'), findsOneWidget);
    expect(find.text('38 人已报名'), findsOneWidget);
    expect(firstRoster, findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('review-orders'),
        theme: KingTheme.dark,
        locale: kingSupportedLocales.first,
        supportedLocales: kingSupportedLocales,
        localizationsDelegates: kingLocalizationDelegates,
        home: MemberOrdersPage(reviewOnly: true, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('我的订单'), findsOneWidget);
    final nextOrder = find.text('星期五 12月11日 · 已报名 · 审核样例');
    expect(nextOrder, findsOneWidget);
    await tester.tap(nextOrder);
    await tester.pumpAndSettle();
    expect(find.text('活动订单'), findsOneWidget);
    expect(nextOrder, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: !const bool.fromEnvironment('KINGCLUB_AA_INVITATION_REVIEW'));

  testWidgets('AA review keeps the roster and invitation on the activity', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: KingTheme.dark,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: TogetherInvitationReview(title: '99元周五卡颜派对'),
          ),
        ),
      ),
    );
    expect(find.text('活动流程演示'), findsNothing);
    expect(find.text('我的卡座'), findsNothing);
    await tester.tap(find.text('更多成员（7）'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('一一'), findsOneWidget);
    expect(find.text('一一'), findsNothing);
    await tester.tap(find.bySemanticsLabel('邀请新成员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('微信'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('小夏'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('发送邀请 · 预览'));
    await tester.pumpAndSettle();
    expect(find.text('打开小程序'), findsOneWidget);
    expect(find.text('打开 App'), findsOneWidget);
    await tester.tap(find.text('打开 App'));
    await tester.pumpAndSettle();
    expect(find.text('活动报名'), findsOneWidget);
    expect(find.text('入场二维码 · 审核样例'), findsNothing);
    semantics.dispose();
  });

  testWidgets('Friday order automatically reveals the table at noon', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    final release = fridayInvitationReviewRelease(1);
    var now = release.subtract(const Duration(seconds: 2));
    await tester.pumpWidget(
      MaterialApp(
        theme: KingTheme.dark,
        home: FridayInvitationReviewOrderPage(week: 1, clock: () => now),
      ),
    );
    expect(find.text('我的卡座'), findsNothing);
    expect(find.text('入场二维码 · 审核样例'), findsNothing);
    now = release;
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('我的卡座'), findsOneWidget);
    expect(find.bySemanticsLabel('第一排男生'), findsOneWidget);
    expect(find.bySemanticsLabel('第二排女生'), findsOneWidget);
    expect(find.text('入场二维码 · 审核样例'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('compact card expands to editorial detail and returns', (
    tester,
  ) async {
    await mount(
      tester,
      Feed()
        ..compact = true
        ..cardPublisher = 'store',
    );
    expect(
      find.byKey(const ValueKey('together-compact-future')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('together-card-future')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(TogetherActivityPage),
        matching: find.byKey(const ValueKey('together-artwork-region-future')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(TogetherActivityPage),
        matching: find.byType(TogetherStoreLogo),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('together-close-detail')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('together-compact-future')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });
  testWidgets('ended recommendation stays visible and opens read-only detail', (
    tester,
  ) async {
    var joins = 0;
    await mount(tester, Feed()..ended = true, join: (_) async => joins++);
    expect(find.text('已结束'), findsOneWidget);
    final button = find.byKey(const ValueKey('together-join-future'));
    await tester.tap(button);
    await tester.pumpAndSettle();

    final detail = find.byType(TogetherActivityPage);
    expect(detail, findsOneWidget);
    final action = tester.widget<TogetherActivityAction>(
      find.descendant(
        of: detail,
        matching: find.byType(TogetherActivityAction),
      ),
    );
    expect(action.label, '已结束');
    expect(action.onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('together-close-detail')));
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(detail, findsOneWidget);
    expect(joins, 0);
  });
  testWidgets('unselected cards stay hidden through both opaque transitions', (
    tester,
  ) async {
    final repo = Feed()..includeOther = true;
    await mount(tester, repo);
    final other = find.byKey(
      const ValueKey('today-card-visibility-other'),
      skipOffstage: false,
    );
    expect(tester.widget<Opacity>(other).opacity, 1);
    await tester.tap(find.byKey(const ValueKey('together-join-future')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump();
    expect(tester.widget<Opacity>(other).opacity, 0);
    expect(
      tester
          .widget<Opacity>(
            find.byKey(
              const ValueKey('today-header-visibility'),
              skipOffstage: false,
            ),
          )
          .opacity,
      0,
    );
    final scaffold = tester.widget<Scaffold>(
      find.descendant(
        of: find.byType(TogetherActivityPage),
        matching: find.byType(Scaffold),
      ),
    );
    expect(scaffold.backgroundColor?.a, 1);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('together-close-detail')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.widget<Opacity>(other).opacity, 0);
    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(other).opacity, 1);
    expect(repo.calls, [TogetherFeedView.recommendations]);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'both card trees survive Hero handoff without remounting images',
    (tester) async {
      final repo = Feed();
      await mount(tester, repo);
      final cards = find.byType(TogetherArtworkContrast, skipOffstage: false);
      final source = tester.state(cards);
      await tester.tap(find.byKey(const ValueKey('together-join-future')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      await tester.pump();
      final states = tester.stateList(cards).toList();
      expect(states, hasLength(3));
      expect(states, contains(same(source)));
      final target = states[1];
      await tester.pumpAndSettle();
      expect(tester.stateList(cards), contains(same(target)));
      await tester.tap(find.byKey(const ValueKey('together-close-detail')));
      await tester.pumpAndSettle();
      expect(tester.state(cards), same(source));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'flight grows only artwork while footer controls keep their size',
    (tester) async {
      await mount(tester, Feed());
      final source = find.byKey(const ValueKey('together-join-future'));
      final before = tester.getRect(
        find.descendant(
          of: source,
          matching: find.byKey(const ValueKey('together-action-pill')),
        ),
      );
      await tester.tap(source);
      await tester.pump();
      Future<void> checkFlight() async {
        final flight = find.byKey(
          const ValueKey('together-card-flight-content'),
        );
        expect(flight, findsOneWidget);
        final button = find.descendant(
          of: flight,
          matching: find.byKey(const ValueKey('together-action-pill')),
        );
        expect(tester.getRect(button).size, before.size);
        final seats = tester.widget<TogetherMemberAvatar>(
          find.descendant(
            of: flight,
            matching: find.byType(TogetherMemberAvatar),
          ),
        );
        expect(seats.size, 48);
        final title = tester.widget<Text>(
          find.descendant(
            of: flight,
            matching: find.byKey(
              const ValueKey('together-editorial-title-future'),
            ),
          ),
        );
        expect(title.style!.fontSize, 24);
        expect(
          find.descendant(
            of: flight,
            matching: find.byType(TogetherActivityAction),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: flight, matching: find.byType(FittedBox)),
          findsNothing,
        );
        expect(
          tester
              .getRect(
                find.descendant(
                  of: flight,
                  matching: find.byType(TogetherMemberAvatar),
                ),
              )
              .size,
          const Size(48, 48),
        );
      }

      await tester.pump(const Duration(milliseconds: 90));
      await checkFlight();
      await tester.pump(const Duration(milliseconds: 90));
      await checkFlight();
      await tester.pumpAndSettle();
      final detail = find.byType(TogetherActivityPage);
      final detailPill = find.descendant(
        of: detail,
        matching: find.byKey(const ValueKey('together-action-pill')),
      );
      expect(tester.getRect(detailPill).size, before.size);
      await tester.tap(find.byKey(const ValueKey('together-close-detail')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await checkFlight();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('expansion keeps content without blur or loading indicators', (
    tester,
  ) async {
    final repo = Feed();
    await mount(tester, repo);
    await tester.tap(find.byKey(const ValueKey('together-join-future')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pump();
    expect(repo.detailCalls, 0);
    expect(find.text('参加须知'), findsNothing);
    expect(
      find.byKey(const ValueKey('together-card-flight-content')),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is BackdropFilter && widget.enabled,
      ),
      findsNothing,
    );
    await tester.pumpAndSettle();
    expect(repo.detailCalls, 1);
    expect(find.text('参加须知'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('together-close-detail')));
    await tester.pumpAndSettle();
    expect(repo.calls, [TogetherFeedView.recommendations]);
    expect(find.text('加入'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('together-card-flight-content')),
      findsNothing,
    );
  });
  testWidgets(
    'Today uses cross-date feed and menu preserves exact classification',
    (tester) async {
      final repo = Feed();
      await mount(tester, repo);
      expect(find.text('推荐'), findsOneWidget);
      expect(repo.calls, [TogetherFeedView.recommendations]);
      expect(find.byType(TogetherAvailableRow), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('today-menu')));
      await tester.pumpAndSettle();
      for (final label in ['返回首页', '切换城市', '切换商店', '选择时间', '今日推荐']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'first View opens detail, marks only successful read, Join buys directly',
    (tester) async {
      var buys = 0;
      final repo = Feed();
      await mount(
        tester,
        repo,
        join: (_) async {
          buys++;
        },
      );
      expect(find.text('查看'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('together-join-future')));
      await tester.pumpAndSettle();
      expect(find.byType(TogetherActivityPage), findsOneWidget);
      final detail = find.descendant(
        of: find.byType(TogetherActivityPage),
        matching: find.byKey(const ValueKey('together-join-future')),
      );
      expect(
        find.descendant(of: detail, matching: find.text('加入')),
        findsOneWidget,
      );
      await tester.tap(detail);
      await tester.pumpAndSettle();
      expect(buys, 1);
      await tester.tap(find.byKey(const ValueKey('together-close-detail')));
      await tester.pumpAndSettle();
      expect(find.text('加入'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('together-join-future')));
      await tester.pumpAndSettle();
      expect(buys, 2);
      expect(find.byType(TogetherActivityPage), findsNothing);
      // Card body continues to show detail even after View has unlocked Join.
      await tester.tap(find.byKey(const ValueKey('together-card-future')));
      await tester.pumpAndSettle();
      expect(find.byType(TogetherActivityPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('failed detail never unlocks direct purchase', (tester) async {
    final repo = Feed()..failDetail = true;
    await mount(tester, repo);
    await tester.tap(find.byKey(const ValueKey('together-join-future')));
    await tester.pumpAndSettle();
    expect(find.textContaining('暂时无法加载活动详情'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('together-close-detail')));
    await tester.pumpAndSettle();
    expect(find.text('查看'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('unused ticket menu opens original ticket layout', (
    tester,
  ) async {
    final repo = Feed();
    await mount(tester, repo);
    await tester.tap(find.byKey(const ValueKey('today-avatar-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('可用活动券'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, TogetherFeedView.tickets);
    expect(find.byType(TogetherPartyCard), findsOneWidget);
    expect(find.text('返回今日'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  test(
    'viewed activity preference is bounded and isolated by member',
    () async {
      final a = TogetherReadHistory('a');
      await a.mark('event-one');
      expect(await TogetherReadHistory('a').load(), contains('event-one'));
      expect(await TogetherReadHistory('b').load(), isEmpty);
    },
  );
}
