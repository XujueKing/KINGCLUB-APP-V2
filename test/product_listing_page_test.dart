import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/features/auth/domain/auth_repository.dart';
import 'package:kingclub/src/features/commerce/presentation/product_listing_page.dart';

void main() {
  testWidgets('denied and failed reads end loading and can be refreshed', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ProductListingPage(
          call: (_) async {
            if (++attempts == 1) {
              throw const AuthFailure('INVENTORY_LISTING_FORBIDDEN', '');
            }
            if (attempts == 2) throw const AuthFailure('NETWORK_ERROR', '');
            return {'storeRef': 'store'};
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot manage products'), findsOneWidget);
    expect(find.text('Loading products'), findsNothing);
    expect(find.text('All products'), findsNothing);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not load products'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.text('All products'), findsOneWidget);
  });

  testWidgets(
    'phone review is visible only for the trusted superadministrator and uses one action response',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      var superadmin = false;
      Future<Map<String, dynamic>> call(Map<String, dynamic> p) async {
        calls.add(p);
        return {
          'storeRef': 'test-store',
          'listingPermissions': {
            'submit': true,
            'direct': superadmin,
            'review': superadmin,
          },
          'products': [
            {
              'productRef': 'sku',
              'names': {'en': 'Test product'},
              'specifications': {'en': '500ml'},
              'listed': true,
              'revision': 1,
            },
          ],
          if (p['action'] == 'listing_context')
            'requests': [
              {
                'applicationRef': '00000000-0000-4000-8000-000000000001',
                'productRef': 'sku',
                'listed': false,
                'status': 'pending',
              },
            ]
          else
            'listingRequests': [],
        };
      }

      Widget page() => MaterialApp(home: ProductListingPage(call: call));
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      expect(find.text('Approve'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      superadmin = true;
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(calls.last['action'], 'review_listing');
      expect(calls.last['approved'], true);
      expect(
        calls.where((c) => c['action'] == 'listing_context'),
        hasLength(2),
      );
      expect(find.text('No pending applications'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'confirm the product and price once and use the returned revision to disable',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      Future<Map<String, dynamic>> call(Map<String, dynamic> p) async {
        calls.add(p);
        return {
          'storeRef': 'store',
          'listingPermissions': {'direct': true, 'submit': true},
          'products': [
            {
              'productRef': 'sku',
              'names': {'en': 'Party set'},
              'specifications': {'en': '6 bottles'},
              'priceCents': 9905,
              'listed': 1,
              'togetherAllowed': calls.length == 2 ? 1 : 0,
              'revision': calls.length + 3,
            },
          ],
          'listingRequests': [],
        };
      }

      await tester.pumpWidget(
        MaterialApp(home: ProductListingPage(call: call)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('All products'));
      await tester.pumpAndSettle();
      final toggle = find.widgetWithText(
        SwitchListTile,
        'Use as activity package',
      );
      expect(find.text('Base price per table ¥99.05'), findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(
        find.text('Party set 6 bottles\nBase price per table ¥99.05'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(calls, hasLength(1));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enable'));
      await tester.pumpAndSettle();
      expect(calls, hasLength(2));
      expect(calls.last, {
        'action': 'set_together_package',
        'storeRef': 'store',
        'productRef': 'sku',
        'revision': 4,
        'requestId': isNotEmpty,
        'togetherAllowed': true,
      });
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(calls, hasLength(3));
      expect(calls.last['revision'], 5);
      expect(calls.last['togetherAllowed'], false);
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    },
  );

  testWidgets(
    'official publishing confirms the existing owner and reads back the activated state',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      Future<Map<String, dynamic>> call(Map<String, dynamic> p) async {
        calls.add(p);
        return {
          'storeRef': 'store',
          'listingPermissions': {'direct': true},
          'partyPublisher': {
            'storeName': 'Venue',
            'ownerName': 'Owner name',
            'ownerRef': 'owner-ref',
            'status': calls.length == 1 ? 'missing' : 'active',
          },
        };
      }

      await tester.pumpWidget(
        MaterialApp(home: ProductListingPage(call: call)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Activity publisher'), findsNothing);
      await tester.tap(find.text('All products'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enable official publishing'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Venue\nOwner Owner name (owner-ref)'),
        findsOneWidget,
      );
      expect(calls, hasLength(1));
      await tester.tap(find.text('Enable'));
      await tester.pumpAndSettle();
      expect(calls, hasLength(2));
      expect(calls.last, {
        'action': 'activate_party_publisher',
        'ownerRef': 'owner-ref',
        'storeRef': 'store',
        'requestId': isNotEmpty,
      });
      expect(find.text('Venue · Enabled'), findsOneWidget);
      expect(find.text('Enable official publishing'), findsNothing);
    },
  );

  testWidgets(
    'only direct operators get package controls and blocked products can only be disabled',
    (tester) async {
      Future<void> show({
        bool direct = true,
        bool supported = true,
        bool listed = true,
        bool pending = false,
        bool enabled = false,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: ProductListingPage(
              key: UniqueKey(),
              call: (_) async => {
                'storeRef': 'store',
                'listingPermissions': {'direct': direct, 'submit': true},
                'partyPublisher': {
                  'storeName': 'Venue',
                  'ownerRef': 'owner-ref',
                  'status': 'disabled',
                },
                'products': [
                  {
                    'productRef': 'sku',
                    'names': {'en': 'Party set'},
                    'priceCents': 9900,
                    'listed': listed,
                    if (supported) 'togetherAllowed': enabled,
                  },
                ],
                'requests': [
                  if (pending) {'productRef': 'sku'},
                ],
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('All products'));
        await tester.pumpAndSettle();
      }

      final toggle = find.widgetWithText(
        SwitchListTile,
        'Use as activity package',
      );
      await show(direct: false);
      expect(toggle, findsNothing);
      expect(find.text('Activity publisher'), findsNothing);
      await show(supported: false);
      expect(toggle, findsNothing);
      expect(find.text('Venue · Disabled'), findsOneWidget);
      expect(find.text('Enable official publishing'), findsNothing);
      await show(listed: false);
      expect(tester.widget<SwitchListTile>(toggle).onChanged, isNull);
      await show(pending: true);
      expect(tester.widget<SwitchListTile>(toggle).onChanged, isNull);
      await show(enabled: true, listed: false, pending: true);
      expect(tester.widget<SwitchListTile>(toggle).onChanged, isNotNull);
    },
  );
}
