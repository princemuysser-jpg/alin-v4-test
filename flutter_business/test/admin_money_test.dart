import 'package:alin_business/core/business_finance_parties.dart';
import 'package:alin_business/widgets/admin_accounts_view.dart';
import 'package:alin_business/widgets/admin_finance_view.dart';
import 'package:alin_business/widgets/admin_store_view.dart';
import 'package:alin_business/widgets/settlement_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final accounts = <Map<String, dynamic>>[
  {'id': 'T1', 'role': 'teacher', 'name': 'أ. مصطفى محمد نعمت الجبوري', 'area': 'كركوك', 'status': 'active', 'username': 'mustafa'},
  {'id': 'T2', 'role': 'teacher', 'name': 'أ. علي', 'status': 'active'},
  {'id': 'L1', 'role': 'library', 'name': 'مكتبة النور للقرطاسية والطباعة', 'area': 'الأسرى والمفقودين', 'status': 'active'},
  {'id': 'C1', 'role': 'courier', 'name': 'حيدر المندوب', 'area': 'الواسطي', 'status': 'active'},
  {'id': 'C2', 'role': 'courier', 'name': 'مندوب جديد', 'status': 'pending'},
  {'id': 'P1', 'role': 'printer', 'name': 'مطبعة الرافدين', 'status': 'inactive'},
  {'id': 'A1', 'role': 'admin', 'name': 'المدير', 'status': 'active', 'admin_level': 'super_admin'},
  {'id': 'X1', 'role': 'teacher', 'name': 'محذوف', 'status': 'active', 'deleted_at': '2026-01-01'},
];

final balances = <String, Map<String, dynamic>>{
  'teacher:T1': {'remaining': 61260},
  'teacher:T2': {'remaining': 0},
  'library:L1': {'remaining': 12500},
  'delegate:C1': {'remaining': 1235000},
  // C2 and P1 failed to load.
};

Future<void> setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget host(Widget child, Size size, {double textScale = 1}) => MaterialApp(
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: child),
    ),
  ),
);

const sizes = [Size(390, 2400), Size(1440, 1600)];

void main() {
  group('BusinessFinanceParties', () {
    final parties = BusinessFinanceParties.fromAccounts(accounts);

    test('only live finance accounts become parties', () {
      expect(parties.map((p) => p.id), ['T1', 'T2', 'L1', 'C1', 'C2', 'P1']);
      expect(parties.firstWhere((p) => p.id == 'C1').key, 'delegate:C1');
    });

    test('teachers are paid, collectors hand money in', () {
      expect(BusinessFinanceParties.direction('teacher'), MoneyDirection.byYou);
      for (final role in ['library', 'courier', 'delegate', 'printer']) {
        expect(BusinessFinanceParties.direction(role), MoneyDirection.toYou);
      }
    });

    test('open balances skip zero and missing, biggest first', () {
      final toYou =
          BusinessFinanceParties.open(parties, balances, MoneyDirection.toYou);
      expect(toYou.map((b) => b.party.id), ['C1', 'L1']);
      expect(toYou.first.remaining, 1235000);
      final byYou =
          BusinessFinanceParties.open(parties, balances, MoneyDirection.byYou);
      expect(byYou.map((b) => b.party.id), ['T1']);
    });

    test('copies sold count delivered booklet items only', () {
      final sold = BusinessFinanceParties.bookletCopiesSold([
        {'kind': 'booklet', 'item_id': 'B1', 'qty': 2, 'status': 'completed'},
        {'kind': 'booklet', 'item_id': 'B1', 'qty': 1, 'status': 'delivered'},
        {'kind': 'booklet', 'item_id': 'B1', 'qty': 5, 'status': 'cancelled'},
        {'kind': 'booklet', 'item_id': 'B2', 'qty': null, 'status': 'done'},
        {'kind': 'product', 'item_id': 'B1', 'qty': 9, 'status': 'completed'},
      ], const {'completed', 'delivered', 'done'});
      expect(sold, {'B1': 3, 'B2': 1});
    });

    test('platform share and booklet status', () {
      expect(
        BusinessFinanceParties.platformShare({
          'price': 6000,
          'platform_share_percent': 25,
        }),
        1500,
      );
      expect(BusinessFinanceParties.bookletStatus({'publish_status': 'pending'}), 'review');
      expect(BusinessFinanceParties.bookletStatus({'publish_status': 'draft', 'published': true}), 'published');
      expect(BusinessFinanceParties.bookletStatus({'publish_status': 'archived'}), 'hidden');
      expect(BusinessFinanceParties.bookletStatus({}), 'draft');
    });

    test('open suppliers', () {
      final rows = BusinessFinanceParties.openSuppliers([
        {'supplier_key': 'a', 'pending_amount': 0},
        {'supplier_key': 'b', 'pending_amount': 500},
        {'supplier_key': 'c', 'pending_amount': '9000'},
      ]);
      expect(rows.map((r) => r['supplier_key']), ['c', 'b']);
    });
  });

  group('AdminFinanceView', () {
    final parties = BusinessFinanceParties.fromAccounts(accounts);

    Future<List<String>> pump(
      WidgetTester tester,
      Size size, {
      double textScale = 1,
      Map<String, dynamic>? overview = const {
        'platform_profit': 432992,
        'collector_remaining': 1247500,
        'teacher_remaining': 61260,
        'book_supplier_pending': 9000,
      },
      int missing = 0,
    }) async {
      final events = <String>[];
      await setSize(tester, size);
      await tester.pumpWidget(host(
        AdminFinanceView(
          overview: overview,
          toYou: BusinessFinanceParties.open(parties, balances, MoneyDirection.toYou),
          byYou: BusinessFinanceParties.open(parties, balances, MoneyDirection.byYou),
          suppliers: const [
            {'supplier_key': 'printer:P1', 'supplier_name': 'مطبعة الرافدين', 'pending_amount': 9000, 'orders_count': 3},
          ],
          balancesLoading: false,
          balancesMissing: missing,
          receipts: const [
            {'id': 'S1', 'receipt_number': 'RC-261218103000-ab12c', 'party_id': 'C1', 'amount': 50000, 'status': 'received', 'created_at': '2026-12-18T10:30:00'},
            {'id': 'S2', 'receipt_number': 'RC-261217090000-zz99x', 'party_id': 'T1', 'amount': 20000, 'status': 'paid', 'created_at': '2026-12-17T09:00:00'},
            {'id': 'S3', 'party_id': 'L1', 'amount': 1000, 'status': 'reversed', 'created_at': '2026-12-16'},
          ],
          receiptParty: (r) => accounts.firstWhere((a) => a['id'] == r['party_id'])['name'] as String,
          busyKey: null,
          onSettle: (b) => events.add('settle:${b.party.key}:${b.remaining}'),
          onSettleSupplier: (s) => events.add('supplier:${s['supplier_key']}'),
          onOpenStatement: (p) => events.add('statement:${p.id}'),
          onOpenReceipts: () => events.add('receipts'),
          onOpenDetails: () => events.add('details'),
          onRetryBalances: () => events.add('retry'),
        ),
        size,
        textScale: textScale,
      ));
      await tester.pumpAndSettle();
      return events;
    }

    for (final size in sizes) {
      testWidgets('lays out at ${size.width.toInt()}', (tester) async {
        final events = await pump(tester, size);
        expect(tester.takeException(), isNull);
        expect(find.text('إلك: منو لازم يسلمك'), findsOneWidget);
        expect(find.text('عليك: منو لازم تدفعله'), findsOneWidget);
        expect(find.text('استلمت المبلغ'), findsNWidgets(2));
        expect(find.text('سدّد'), findsNWidgets(2));

        await tester.tap(find.text('استلمت المبلغ').first);
        expect(events, ['settle:delegate:C1:1235000']);
        await tester.tap(find.text('سدّد').last);
        expect(events.last, 'supplier:printer:P1');
        await tester.tap(find.text('حيدر المندوب').first);
        expect(events.last, 'statement:C1');
        await tester.tap(find.text('كل السندات'));
        expect(events.last, 'receipts');
      });
    }

    testWidgets('large text on a phone does not overflow', (tester) async {
      await pump(tester, const Size(360, 3200), textScale: 1.6);
      expect(tester.takeException(), isNull);
    });

    testWidgets('missing service shows unavailable, never zero', (tester) async {
      final events = await pump(tester, const Size(390, 2400), overview: null, missing: 2);
      expect(tester.takeException(), isNull);
      expect(find.text('غير متوفر'), findsNWidgets(3));
      expect(find.textContaining('تعذر تحميل رصيد 2 حساب'), findsOneWidget);
      await tester.tap(find.text('أعد المحاولة'));
      expect(events, ['retry']);
    });
  });

  group('settlement dialog', () {
    testWidgets('refuses more than the balance, then confirms', (tester) async {
      await setSize(tester, const Size(390, 844));
      SettlementInput? result;
      await tester.pumpWidget(host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showSettlementDialog(
                context,
                name: 'حيدر المندوب',
                direction: MoneyDirection.toYou,
                remaining: 50000,
              );
            },
            child: const Text('open'),
          ),
        ),
        const Size(390, 844),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('استلام مبلغ — حيدر المندوب'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '60000');
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(find.textContaining('المبلغ أكبر من المتبقي'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '20000');
      await tester.tap(find.text('تحويل'));
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(find.textContaining('يبقى عليه 30,000 د.ع'), findsOneWidget);
      await tester.tap(find.text('ثبّت الاستلام'));
      await tester.pumpAndSettle();
      expect(result?.amount, 20000);
      expect(result?.method, 'transfer');
    });

    testWidgets('cancel returns nothing', (tester) async {
      await setSize(tester, const Size(390, 844));
      var closed = false;
      SettlementInput? result;
      await tester.pumpWidget(host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showSettlementDialog(
                context,
                name: 'أ. علي',
                direction: MoneyDirection.byYou,
                remaining: 1000,
              );
              closed = true;
            },
            child: const Text('open'),
          ),
        ),
        const Size(390, 844),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('تسديد مبلغ — أ. علي'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(result, isNull);
    });
  });

  group('AdminStoreView', () {
    final booklets = <Map<String, dynamic>>[
      {'id': 'B1', 'title': 'ملزمة الرياضيات للصف الثالث المهني الفصل الأول والثاني', 'teacher_id': 'T1', 'subject': 'رياضيات', 'grade': 'الثالث', 'price': 6000, 'platform_share_percent': 25, 'publish_status': 'published'},
      {'id': 'B2', 'title': 'ملزمة الفيزياء', 'teacher_id': 'T2', 'price': 5000, 'platform_share_percent': 20, 'publish_status': 'review'},
      {'id': 'B3', 'title': 'مسودة', 'price': 0, 'publish_status': 'draft'},
      {'id': 'B4', 'title': 'محذوفة', 'publish_status': 'published', 'deleted_at': '2026-01-01'},
    ];

    Future<List<String>> pump(WidgetTester tester, Size size, {double textScale = 1}) async {
      final events = <String>[];
      await setSize(tester, size);
      await tester.pumpWidget(host(
        AdminStoreView(
          booklets: booklets,
          products: const [
            {'id': 'P1', 'name': 'دفتر سلك 100 ورقة', 'stock': 0, 'low_stock_limit': 5, 'status': 'published'},
            {'id': 'P2', 'name': 'أقلام', 'stock': 3, 'low_stock_limit': 5, 'status': 'published'},
          ],
          lowStock: const [
            {'id': 'P1', 'name': 'دفتر سلك 100 ورقة', 'stock': 0},
            {'id': 'P2', 'name': 'أقلام', 'stock': 3},
          ],
          copiesSold: const {'B1': 1234, 'B2': 2},
          teacherName: (id) => {'T1': 'أ. مصطفى', 'T2': 'أ. علي'}[id] ?? '',
          onAddBooklet: () => events.add('add'),
          onManageBooklets: () => events.add('booklets'),
          onManageProducts: () => events.add('products'),
          onManageCategories: () => events.add('categories'),
          onManageBanners: () => events.add('banners'),
        ),
        size,
        textScale: textScale,
      ));
      await tester.pumpAndSettle();
      return events;
    }

    for (final size in sizes) {
      testWidgets('lays out at ${size.width.toInt()}', (tester) async {
        final events = await pump(tester, size);
        expect(tester.takeException(), isNull);
        expect(find.text('محذوفة'), findsNothing);
        expect(find.text('راجعها'), findsOneWidget);
        expect(find.text('خلص'), findsOneWidget);
        await tester.tap(find.text('راجعها'));
        expect(events, ['booklets']);

        final chip = find.widgetWithText(ChoiceChip, 'منشورة');
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expect(find.text('ملزمة الفيزياء'), findsNothing);
        expect(find.textContaining('ملزمة الرياضيات'), findsOneWidget);
      });
    }

    testWidgets('large text on a phone does not overflow', (tester) async {
      await pump(tester, const Size(360, 3200), textScale: 1.6);
      expect(tester.takeException(), isNull);
    });
  });

  group('AdminAccountsView', () {
    Future<List<String>> pump(WidgetTester tester, Size size, {double textScale = 1}) async {
      final events = <String>[];
      await setSize(tester, size);
      await tester.pumpWidget(host(
        AdminAccountsView(
          accounts: accounts,
          balances: balances,
          balancesLoading: false,
          onCreate: () => events.add('create'),
          onEdit: (a) => events.add('edit:${a['id']}'),
          onOpenStatement: (a) => events.add('statement:${a['id']}'),
        ),
        size,
        textScale: textScale,
      ));
      await tester.pumpAndSettle();
      return events;
    }

    for (final size in sizes) {
      testWidgets('lays out at ${size.width.toInt()}', (tester) async {
        final events = await pump(tester, size);
        expect(tester.takeException(), isNull);
        expect(find.text('محذوف'), findsNothing);
        expect(find.text('إلك '), findsNWidgets(2));
        expect(find.text('عليك '), findsOneWidget);
        expect(find.text('مسوّى'), findsOneWidget);
        expect(find.text('غير متوفر'), findsNWidgets(2));
        expect(find.text('مدير عام'), findsOneWidget);
        // With "all" selected the list is split by kind.
        expect(find.text('المندوبون'), findsOneWidget);
        // The pending account comes first.
        expect(find.text('ينتظر موافقتك'), findsOneWidget);

        await tester.tap(find.text('مندوب جديد'));
        expect(events, ['edit:C2']);

        await tester.tap(find.text('إضافة حساب'));
        expect(events.last, 'create');

        await tester.tap(find.widgetWithText(ChoiceChip, 'مكتبات'));
        await tester.pumpAndSettle();
        expect(find.text('حيدر المندوب'), findsNothing);
        expect(find.text('مكتبة النور للقرطاسية والطباعة'), findsOneWidget);
        if (size.width >= 900) {
          await tester.tap(find.text('كشف الحساب'));
        } else {
          await tester.tap(find.text('كشف'));
        }
        expect(events.last, 'statement:L1');
      });
    }

    testWidgets('large text on a phone does not overflow', (tester) async {
      await pump(tester, const Size(360, 3200), textScale: 1.6);
      expect(tester.takeException(), isNull);
    });
  });
}
