import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:mobo_crm/global_methods/widgets/active_filters_badge.dart';
import 'package:mobo_crm/global_methods/widgets/forms/mobo_submit_button.dart';
import 'package:mobo_crm/global_methods/widgets/no_results_empty_state.dart';
import 'package:mobo_crm/global_methods/widgets/pagination_controls.dart';
import 'package:mobo_crm/global_methods/widgets/pinned_action_bar.dart';
import 'package:mobo_crm/utils/app_theme.dart';

Widget _host(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: ThemeData(brightness: brightness),
    home: Scaffold(body: Center(child: child)),
  );
}

Widget _pagination({
  int totalCount = 200,
  bool hasPrevious = true,
  bool hasNext = true,
  bool showArrows = true,
  VoidCallback? onPrevious,
  VoidCallback? onNext,
}) {
  return _host(
    PaginationControls(
      rangeText: '41-80 / $totalCount',
      totalCount: totalCount,
      hasPrevious: hasPrevious,
      hasNext: hasNext,
      showArrows: showArrows,
      onPrevious: onPrevious ?? () {},
      onNext: onNext ?? () {},
    ),
  );
}

Finder _arrow(IconData icon) => find.byIcon(icon);

Color? _arrowColor(WidgetTester tester, IconData icon) =>
    tester.widget<Icon>(_arrow(icon)).color;

void main() {
  group('PaginationControls', () {
    testWidgets('shows the range and pages both ways', (tester) async {
      var previous = 0;
      var next = 0;
      await tester.pumpWidget(
        _pagination(onPrevious: () => previous++, onNext: () => next++),
      );

      expect(find.text('41-80 / 200'), findsOneWidget);
      await tester.tap(_arrow(HugeIcons.strokeRoundedArrowLeft01));
      await tester.tap(_arrow(HugeIcons.strokeRoundedArrowRight01));
      expect(previous, 1);
      expect(next, 1);
    });

    testWidgets('an unusable arrow stays in place, greyed out and inert',
        (tester) async {
      var previous = 0;
      await tester.pumpWidget(
        _pagination(hasPrevious: false, onPrevious: () => previous++),
      );
      final nextBefore =
          tester.getTopLeft(_arrow(HugeIcons.strokeRoundedArrowRight01));

      expect(_arrow(HugeIcons.strokeRoundedArrowLeft01), findsOneWidget);
      expect(
        _arrowColor(tester, HugeIcons.strokeRoundedArrowLeft01),
        Colors.grey[400],
      );
      expect(
        _arrowColor(tester, HugeIcons.strokeRoundedArrowRight01),
        Colors.black87,
      );
      await tester.tap(_arrow(HugeIcons.strokeRoundedArrowLeft01));
      expect(previous, 0);

      await tester.pumpWidget(_pagination());
      expect(
        tester.getTopLeft(_arrow(HugeIcons.strokeRoundedArrowRight01)),
        nextBefore,
      );
    });

    testWidgets('a single page shows the count without arrows',
        (tester) async {
      await tester.pumpWidget(_pagination(hasPrevious: false, hasNext: false));

      expect(find.text('41-80 / 200'), findsOneWidget);
      expect(_arrow(HugeIcons.strokeRoundedArrowLeft01), findsNothing);
      expect(_arrow(HugeIcons.strokeRoundedArrowRight01), findsNothing);
    });

    testWidgets('a grouped list hides the arrows', (tester) async {
      await tester.pumpWidget(_pagination(showArrows: false));

      expect(find.text('41-80 / 200'), findsOneWidget);
      expect(_arrow(HugeIcons.strokeRoundedArrowRight01), findsNothing);
    });

    testWidgets('an empty list shows no count', (tester) async {
      await tester.pumpWidget(
        _pagination(totalCount: 0, hasPrevious: false, hasNext: false),
      );

      expect(find.textContaining('/ 0'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(PaginationControls),
          matching: find.byType(Container),
        ),
        findsNothing,
      );
    });
  });

  group('FilterStatusPills', () {
    testWidgets('says no filters are applied when nothing narrows the list',
        (tester) async {
      await tester.pumpWidget(_host(const FilterStatusPills(filterCount: 0)));

      expect(find.text('No filters applied'), findsOneWidget);
      expect(find.byType(ActiveFiltersBadge), findsNothing);
      expect(find.byType(GroupByPill), findsNothing);
    });

    testWidgets('shows the count and the group-by field', (tester) async {
      await tester.pumpWidget(
        _host(const FilterStatusPills(filterCount: 3, groupByLabel: 'Stage')),
      );

      expect(find.text('3'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Stage'), findsOneWidget);
      expect(find.text('No filters applied'), findsNothing);
    });

    testWidgets('pills invert to white in dark mode', (tester) async {
      await tester.pumpWidget(
        _host(
          const ActiveFiltersBadge(count: 2),
          brightness: Brightness.dark,
        ),
      );

      final box = tester.widget<Container>(
        find.descendant(
          of: find.byType(ActiveFiltersBadge),
          matching: find.byType(Container),
        ),
      );
      expect((box.decoration! as BoxDecoration).color, Colors.white);
      expect(tester.widget<Text>(find.text('2')).style!.color, Colors.black);
    });
  });

  group('ClearAllFiltersButton', () {
    testWidgets('is a Mobo-outlined button in dark mode too', (tester) async {
      var cleared = 0;
      await tester.pumpWidget(
        _host(
          ClearAllFiltersButton(onPressed: () => cleared++),
          brightness: Brightness.dark,
        ),
      );

      final button =
          tester.widget<OutlinedButton>(find.byType(OutlinedButton));
      final side = button.style!.side!.resolve(<WidgetState>{})!;
      expect(side.color, AppTheme.primaryColor);
      expect(
        button.style!.foregroundColor!.resolve(<WidgetState>{}),
        AppTheme.primaryColor,
      );

      await tester.tap(find.text('Clear All Filters'));
      expect(cleared, 1);
    });
  });

  group('form footer', () {
    testWidgets('PinnedActionBar pads its button off the edges',
        (tester) async {
      await tester.pumpWidget(
        _host(
          const PinnedActionBar(child: SizedBox(height: 48, width: 100)),
        ),
      );

      final paddings = tester
          .widgetList<Padding>(
            find.descendant(
              of: find.byType(PinnedActionBar),
              matching: find.byType(Padding),
            ),
          )
          .map((p) => p.padding);
      expect(paddings, contains(const EdgeInsets.fromLTRB(16, 12, 16, 16)));
    });

    testWidgets('an inactive submit button is grey with a white label',
        (tester) async {
      await tester.pumpWidget(
        _host(
          const MoboSubmitButton(
            label: 'Create Lead',
            isReady: false,
            onPressed: null,
          ),
        ),
      );

      final material = tester.widget<Material>(
        find.descendant(
          of: find.byType(MoboSubmitButton),
          matching: find.byType(Material),
        ),
      );
      expect(material.color, AppTheme.disabledButtonFill);
      expect(
        tester.widget<Text>(find.text('Create Lead')).style!.color,
        AppTheme.disabledButtonText,
      );
    });
  });

  group('AppTheme', () {
    test('form fields get a resting outline only in dark mode', () {
      final light = AppTheme.fieldDecoration(false).enabledBorder!;
      final dark = AppTheme.fieldDecoration(true).enabledBorder!;

      expect(light.borderSide, BorderSide.none);
      expect(dark.borderSide.color, Colors.grey[700]);
      expect(dark.borderSide.width, 1);
    });

    test('an error still outlines the field red in dark mode', () {
      final dark = AppTheme.fieldDecoration(true, hasError: true).enabledBorder!;

      expect(dark.borderSide.color, StatusColors.statusRed);
    });

    test('the checkbox is a Mobo outline, Mobo fill and white tick', () {
      final checkbox = AppTheme.checkboxTheme;

      expect(
        checkbox.fillColor!.resolve({WidgetState.selected}),
        AppTheme.primaryColor,
      );
      expect(checkbox.fillColor!.resolve(<WidgetState>{}), Colors.transparent);
      expect(checkbox.checkColor!.resolve(<WidgetState>{}), AppTheme.white);
      expect(
        WidgetStateProperty.resolveAs<BorderSide?>(
          checkbox.side,
          <WidgetState>{},
        )!.color,
        AppTheme.primaryColor,
      );
    });
  });
}
