import 'package:flutter/material.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:mobo_crm/screens/quotation/widgets/other_info.dart';
import 'package:mobo_crm/screens/quotation/widgets/product_screen.dart';
import 'package:mobo_crm/screens/quotation/provider/quotation_form_provider.dart';
import 'package:mobo_crm/screens/quotation/provider/quotation_view_provider.dart';
import 'package:mobo_crm/screens/quotation/widgets/signature.dart';
import 'package:provider/provider.dart';

/// Scrollable tab bar that navigates between the sections of the quotation form.
class QuotationTabBar extends StatefulWidget {
  const QuotationTabBar({super.key});

  @override
  State<QuotationTabBar> createState() => _QuotationTabBarState();
}

/// State for [QuotationTabBar]; keeps the selected pill scrolled into view as
/// the tab controller changes.
class _QuotationTabBarState extends State<QuotationTabBar> {
  /// Scroll controller of the horizontally scrolling pill row.
  final ScrollController _tabScrollController = ScrollController();
  /// Tab controller currently being listened to; swapped when the ambient
  /// controller changes.
  TabController? _tabController;
  /// One key per tab, used to locate each pill's render object when scrolling
  /// it into view.
  List<GlobalKey> _tabKeys = [];
  /// Last tab index the row was scrolled to during a swipe animation, to avoid
  /// repeated scrolls.
  int _lastScrolledIndex = -1;

  @override
  void dispose() {
    _tabScrollController.dispose();
    _tabController?.removeListener(_onTabChanged);
    _tabController?.animation?.removeListener(_onAnimationChanged);
    super.dispose();
  }

  /// Starts listening to [controller] (and its swipe animation), detaching from
  /// the previous controller first.
  void _attachController(TabController controller, int tabCount) {
    if (_tabController == controller) return;
    _tabController?.removeListener(_onTabChanged);
    _tabController?.animation?.removeListener(_onAnimationChanged);
    _tabController = controller;
    controller.addListener(_onTabChanged);
    controller.animation?.addListener(_onAnimationChanged);
  }

  /// Scrolls the pill row as the tab animation passes the midpoint between two tabs.
  void _onAnimationChanged() {
    if (_tabController == null || !mounted) return;
    final roundedIndex = _tabController!.animation!.value.round();
    if (roundedIndex != _lastScrolledIndex) {
      _lastScrolledIndex = roundedIndex;
      _scrollToTab(roundedIndex);
    }
  }

  /// Scrolls the pill row to the newly selected tab once a tap-driven tab
  /// change has settled.
  void _onTabChanged() {
    if (_tabController == null || !mounted) return;
    if (_tabController!.indexIsChanging) return;
    _scrollToTab(_tabController!.index);
  }

  /// Scrolls the pill for tab [index] to the centre of the row after the current frame.
  void _scrollToTab(int index) {
    if (!mounted || index >= _tabKeys.length) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final key = _tabKeys[index];
      final context = key.currentContext;
      if (context == null) return;
      final renderObject = context.findRenderObject();
      if (renderObject != null && _tabScrollController.hasClients) {
        _tabScrollController.position.ensureVisible(
          renderObject,
          alignment: 0.5,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer3<QuotationFormProvider, QuotationViewProvider,
            OdooClientManager>(
        builder: (context, quotationformprovider, quotationviewprovider,
            clientprovider, child) {
      final tabs = [
        "Order Lines",
        "Other Info",
        "Signature",
      ];

      if (_tabKeys.length != tabs.length) {
        _tabKeys = List.generate(tabs.length, (_) => GlobalKey());
      }

      return DefaultTabController(
        key: ValueKey(tabs.length),
        length: tabs.length,
        child: Builder(builder: (context) {
          final tabController = DefaultTabController.of(context);

          _attachController(tabController, tabs.length);

          final isDark = Theme.of(context).brightness == Brightness.dark;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 0, bottom: 12),
                // Equal-width pills across the full row, as the pipeline
                // form's tabs: the three always fit, so nothing scrolls and
                // the row lines up with the card below.
                child: SizedBox(
                  height: 40,
                  child: AnimatedBuilder(
                    animation: tabController.animation!,
                    builder: (context, _) {
                      final activeIndex =
                          tabController.animation!.value.round();
                      return Row(
                        children: [
                          for (var index = 0; index < tabs.length; index++) ...[
                            if (index > 0) const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                key: _tabKeys[index],
                                onTap: () {
                                  tabController.animateTo(index);
                                  quotationformprovider.indexSelection(index);
                                },
                                child: _buildPillTab(
                                  context: context,
                                  label: tabs[index],
                                  isSelected: activeIndex == index,
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),

              Expanded(
                child: Container(
                  // 12 above the totals bar on every screen size.
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification is ScrollEndNotification) {
                        quotationformprovider
                            .indexSelection(tabController.index);
                      }
                      return false;
                    },
                    child: TabBarView(
                      children: [
                        MainScreen(),
                        OtherInfoScreen(),
                        SignatureWidget(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      );
    });
  }

  /// Builds one pill-shaped tab labelled [label]; the selected pill is inverted
  /// (black in light mode, white in dark mode).
  Widget _buildPillTab({
    required BuildContext context,
    required String label,
    required bool isSelected,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // As mobo Events' segment pills: radius 10, and the selected one inverts
    // to white in dark mode so it still stands out.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: isSelected
            ? (isDark ? Colors.white : Colors.black)
            : (isDark ? Colors.grey[800] : Colors.white),
        border: Border.all(
          color: isSelected
              ? (isDark ? Colors.white : Colors.black)
              : (isDark ? Colors.grey[600]! : Colors.grey[300]!),
          width: 1,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: isSelected
                ? (isDark ? Colors.black : Colors.white)
                : (isDark ? Colors.grey[400] : Colors.grey[700]),
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
