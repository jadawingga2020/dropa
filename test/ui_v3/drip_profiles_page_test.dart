import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/recipes/drip_recipe.dart';
import 'package:dropa/ui_v3/brew_v3_appearance.dart';
import 'package:dropa/ui_v3/brew_v3_recipe_panel.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_tokens.dart';
import 'package:dropa/ui_v3/drip_profiles_page.dart';

DripRecipeBook _fixtureBook() => DripRecipeBook.parse(
  File('assets/recipes/dropa_recipes.json').readAsStringSync(),
);

Widget _app(Widget home) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: BrewV3Colors.bg,
    ),
    home: home,
  );
}

Future<void> _setSurface(
  WidgetTester tester, [
  Size size = const Size(430, 900),
]) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> _scrollTo(
  WidgetTester tester,
  Finder finder, {
  double delta = 220,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'list shows recipe summaries, the "เวลาโดยประมาณ" badge only on flagged '
    'recipes, disclaimer, and detail shows steps, sources and attribution',
    (WidgetTester tester) async {
      await _setSurface(tester);
      final DripRecipeBook book = _fixtureBook();
      await tester.pumpWidget(_app(DripProfilesPage(initialBook: book)));
      await tester.pump();

      expect(find.text('โปรไฟล์ดริป'), findsOneWidget);
      expect(
        find.textContaining('ไม่มีการส่งคำสั่งไปที่ตาชั่ง'),
        findsOneWidget,
      );
      // No apply bar on the list.
      expect(find.byKey(const Key('recipe-apply-button')), findsNothing);

      // First card: Nas Jaafar, not estimated.
      expect(find.byKey(const Key('recipe-card-jaafar2026')), findsOneWidget);
      expect(find.text('Nas Jaafar (Malaysia)'), findsOneWidget);
      expect(find.text('15 g · 200 g · 1:13.3'), findsOneWidget);
      expect(find.text('92 °C'), findsOneWidget);
      expect(find.text('เวลา 02:10'), findsOneWidget);
      expect(
        find.byKey(const Key('recipe-estimated-badge-jaafar2026')),
        findsNothing,
      );

      // Medina: flagged timing_estimated -> badge + "~" time chip.
      final Finder medinaCard = find.byKey(const Key('recipe-card-medina2023'));
      await _scrollTo(tester, medinaCard);
      expect(medinaCard, findsOneWidget);
      expect(
        find.byKey(const Key('recipe-estimated-badge-medina2023')),
        findsOneWidget,
      );
      expect(find.text(DripEstimatedBadge.label), findsWidgets);
      expect(find.text('15.5 g · 250 g · 1:16.1'), findsOneWidget);
      expect(find.text('เวลา ~02:50'), findsOneWidget);

      // Winton: flagged too; Kasuya: not flagged.
      await _scrollTo(tester, find.byKey(const Key('recipe-card-winton2021')));
      expect(
        find.byKey(const Key('recipe-estimated-badge-winton2021')),
        findsOneWidget,
      );
      await _scrollTo(tester, find.byKey(const Key('recipe-card-kasuya2016')));
      expect(
        find.byKey(const Key('recipe-estimated-badge-kasuya2016')),
        findsNothing,
      );

      // Disclaimer + checked date at the bottom of the list.
      await _scrollTo(tester, find.byKey(const Key('recipe-disclaimer')));
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-disclaimer'))).data,
        book.disclaimerTh,
      );
      expect(
        find.text('ตรวจสอบข้อมูล: 2026-12-24 · แอปไม่ส่งคำสั่งเขียนไปยังตาชั่ง'),
        findsOneWidget,
      );

      // Open Medina's detail.
      await _scrollTo(tester, medinaCard, delta: -240);
      await tester.tap(medinaCard);
      await tester.pump();
      expect(find.text('รายละเอียดสูตร'), findsOneWidget);
      expect(find.byKey(const Key('recipe-detail')), findsOneWidget);
      expect(find.text('Carlos Medina (Chile)'), findsOneWidget);
      expect(
        find.byKey(const Key('recipe-detail-estimated-badge')),
        findsOneWidget,
      );
      expect(
        find.text('เวลารวมและจังหวะของแต่ละขั้นเป็นค่าประมาณจากสูตรต้นฉบับ'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('recipe-detail-macros')),
        findsOneWidget,
      );
      expect(find.text('ขั้นการริน (5 ขั้น)'), findsOneWidget);

      // Steps: time, cumulative target, temperature and action.
      expect(find.byKey(const Key('recipe-step-0')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-step-target-0'))).data,
        'เป้าสะสม 50 g',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-step-temp-0'))).data,
        '91 °C',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-step-action-0'))).data,
        'รินวน 50 g',
      );

      // Last step + note + sources.
      await _scrollTo(tester, find.byKey(const Key('recipe-step-4')));
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-step-target-4'))).data,
        'เป้าสะสม 250 g',
      );
      await _scrollTo(tester, find.byKey(const Key('recipe-source-1')));
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-note-text'))).data,
        contains('เวลาจบเป็นค่าประมาณ'),
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-source-host-0'))).data,
        'en.wikipedia.org',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-source-host-1'))).data,
        'slowpoursupply.co',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-source-url-0'))).data,
        'https://en.wikipedia.org/wiki/World_Brewers_Cup',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-source-url-1'))).data,
        contains('slowpoursupply.co/pages/recipe-recap-carlos-medina'),
      );
      await _scrollTo(tester, find.byKey(const Key('recipe-disclaimer')));
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-disclaimer'))).data,
        book.disclaimerTh,
      );

      // The apply bar stays pinned at the bottom of the detail view.
      expect(find.byKey(const Key('recipe-apply-button')), findsOneWidget);
      expect(find.text('ใช้สูตรนี้'), findsOneWidget);

      // Detail back returns to the list without closing the page.
      await tester.tap(find.byKey(const Key('recipe-detail-back')));
      await tester.pump();
      expect(find.byKey(const Key('recipe-list')), findsOneWidget);
      expect(find.byKey(const Key('recipe-apply-button')), findsNothing);
    },
  );

  testWidgets(
    'selected recipe is marked "ใช้อยู่"; apply reports the recipe with its '
    'disclaimer and checked date; non-estimated detail hides the badge',
    (WidgetTester tester) async {
      await _setSurface(tester);
      final DripRecipeBook book = _fixtureBook();
      DripRecipeSelection? picked;
      int closeCalls = 0;
      await tester.pumpWidget(
        _app(
          DripProfilesPage(
            initialBook: book,
            selectedRecipeId: 'jaafar2026',
            onSelected: (DripRecipeSelection selection) => picked = selection,
            onClose: () => closeCalls++,
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('recipe-selected-chip-jaafar2026')),
        findsOneWidget,
      );
      expect(find.text('ใช้อยู่'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recipe-card-jaafar2026')));
      await tester.pump();
      expect(
        find.byKey(const Key('recipe-detail-selected-chip')),
        findsOneWidget,
      );
      expect(find.text('ดริปเปอร์: UFO V3 บนฐาน Hario Switch'), findsOneWidget);
      expect(
        find.byKey(const Key('recipe-detail-estimated-badge')),
        findsNothing,
      );
      expect(find.byKey(const Key('recipe-step-1')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('recipe-step-action-1'))).data,
        'ปิดวาล์ว',
      );
      // Second step has no own temperature -> no temp label on that row.
      expect(find.byKey(const Key('recipe-step-temp-1')), findsNothing);

      await tester.tap(find.byKey(const Key('recipe-apply-button')));
      await tester.pump();
      expect(picked, isNotNull);
      expect(picked!.recipe.id, 'jaafar2026');
      expect(picked!.disclaimerTh, book.disclaimerTh);
      expect(picked!.checked, '2026-12-24');
      // No route to pop in this harness: onSelected notifies the host instead.
      expect(find.byKey(const Key('recipe-detail')), findsOneWidget);

      await tester.tap(find.byKey(const Key('recipe-detail-back')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('recipe-back-button')));
      await tester.pump();
      expect(closeCalls, 1);
    },
  );

  testWidgets(
    'pushed as a route, "ใช้สูตรนี้" pops with the selection and back pops '
    'with null; detail back stays on the page',
    (WidgetTester tester) async {
      await _setSurface(tester);
      final DripRecipeBook book = _fixtureBook();
      DripRecipeSelection? result;

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => Center(
                child: TextButton(
                  key: const Key('open-recipe-page'),
                  onPressed: () async {
                    result = await Navigator.of(context)
                        .push<DripRecipeSelection>(
                          MaterialPageRoute<DripRecipeSelection>(
                            builder: (BuildContext context) =>
                                DripProfilesPage(initialBook: book),
                          ),
                        );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open-recipe-page')));
      await tester.pumpAndSettle();
      expect(find.text('โปรไฟล์ดริป'), findsOneWidget);

      final Finder kasuya = find.byKey(const Key('recipe-card-kasuya2016'));
      await _scrollTo(tester, kasuya);
      await tester.tap(kasuya);
      await tester.pumpAndSettle();
      expect(find.text('รายละเอียดสูตร'), findsOneWidget);
      expect(find.text('Tetsu Kasuya (Japan) 4:6'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recipe-apply-button')));
      await tester.pumpAndSettle();
      expect(result, isNotNull);
      expect(result!.recipe.id, 'kasuya2016');
      expect(result!.disclaimerTh, book.disclaimerTh);
      expect(find.byKey(const Key('open-recipe-page')), findsOneWidget);
      expect(find.byKey(const Key('recipe-apply-button')), findsNothing);

      // Re-open, go to detail, come back to the list, then pop with back.
      result = null;
      await tester.tap(find.byKey(const Key('open-recipe-page')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('recipe-card-jaafar2026')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('recipe-detail-back')));
      await tester.pumpAndSettle();
      expect(find.text('โปรไฟล์ดริป'), findsOneWidget);
      await tester.tap(find.byKey(const Key('recipe-back-button')));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(find.byKey(const Key('open-recipe-page')), findsOneWidget);
    },
  );

  testWidgets('loading, failure and retry states', (WidgetTester tester) async {
    await _setSurface(tester);
    final DripRecipeBook book = _fixtureBook();

    // Loading state until the loader completes.
    final Completer<DripRecipeBook> gate = Completer<DripRecipeBook>();
    await tester.pumpWidget(_app(DripProfilesPage(loader: () => gate.future)));
    await tester.pump();
    expect(find.byKey(const Key('recipe-loading')), findsOneWidget);
    expect(find.text('กำลังโหลดสูตร…'), findsOneWidget);
    expect(find.byKey(const Key('recipe-card-jaafar2026')), findsNothing);

    gate.complete(book);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('recipe-loading')), findsNothing);
    expect(find.byKey(const Key('recipe-card-jaafar2026')), findsOneWidget);

    // Failure state hides the raw error and offers a retry.
    int calls = 0;
    await tester.pumpWidget(
      _app(
        DripProfilesPage(
          key: const ValueKey<String>('retry-page'),
          loader: () async {
            calls++;
            if (calls == 1) {
              throw StateError('boom raw error');
            }
            return book;
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(calls, 1);
    expect(find.byKey(const Key('recipe-error')), findsOneWidget);
    expect(find.text('โหลดสูตรไม่สำเร็จ'), findsOneWidget);
    expect(find.textContaining('boom'), findsNothing);
    expect(find.byKey(const Key('recipe-retry-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('recipe-retry-button')));
    await tester.pump();
    await tester.pump();
    expect(calls, 2);
    expect(find.byKey(const Key('recipe-error')), findsNothing);
    expect(find.byKey(const Key('recipe-card-jaafar2026')), findsOneWidget);
  });

  testWidgets('page follows the selected light theme (Matcha)', (
    WidgetTester tester,
  ) async {
    await _setSurface(tester);
    final DripRecipeBook book = _fixtureBook();
    await tester.pumpWidget(
      _app(
        DripProfilesPage(
          initialBook: book,
          background: const BrewBackgroundSelection.theme(4),
        ),
      ),
    );
    await tester.pump();

    final CustomPaint background = tester.widget<CustomPaint>(
      find.byKey(const Key('brew-theme-background')),
    );
    expect(
      (background.painter! as BrewBackgroundPainter).selection,
      const BrewBackgroundSelection.theme(4),
    );
    final Text title = tester.widget<Text>(
      find.byKey(const Key('recipe-page-title')),
    );
    expect(title.style!.color, kBrewV3LightTextColor);

    final Material card = tester.widget<Material>(
      find
          .ancestor(
            of: find.byKey(const Key('recipe-card-jaafar2026')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(card.color, BrewV3Appearance.light.chartCard);

    final Finder medinaCard = find.byKey(const Key('recipe-card-medina2023'));
    await _scrollTo(tester, medinaCard);
    await tester.tap(medinaCard);
    await tester.pump();
    final Text detailName = tester.widget<Text>(
      find.byKey(const Key('recipe-detail-name')),
    );
    expect(detailName.style!.color, kBrewV3LightTextColor);
    expect(tester.takeException(), isNull);
  });
}
