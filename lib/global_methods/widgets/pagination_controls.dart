import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../utils/app_theme.dart';

/// The record count and previous / next arrows above a paged list.
///
/// Shows only what is useful:
/// * no count when the list is empty, and nothing at all when there is
///   neither a count nor an arrow;
/// * no arrows when everything fits on one page, or when [showArrows] is
///   false (a grouped list pages its groups elsewhere);
/// * on a longer list, an arrow that can't be used stays in place, greyed
///   out (`grey[400]`, `grey[600]` in dark mode) and inert, so it is clear
///   the list has pages and which way they go.
class PaginationControls extends StatelessWidget {
  /// Shown in the count pill, e.g. "1-40 / 132".
  final String rangeText;

  /// Total number of records; zero hides the count pill.
  final int totalCount;

  /// Whether an earlier page exists, enabling the previous arrow.
  final bool hasPrevious;

  /// Whether a later page exists, enabling the next arrow.
  final bool hasNext;

  /// Called when the previous arrow is tapped.
  final VoidCallback onPrevious;

  /// Called when the next arrow is tapped.
  final VoidCallback onNext;

  /// Whether arrows may be shown at all; false for grouped lists that page elsewhere.
  final bool showArrows;

  const PaginationControls({
    super.key,
    required this.rangeText,
    required this.totalCount,
    required this.hasPrevious,
    required this.hasNext,
    required this.onPrevious,
    required this.onNext,
    this.showArrows = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final showCount = totalCount > 0;
    final hasOtherPages = showArrows && (hasPrevious || hasNext);

    if (!showCount && !hasOtherPages) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showCount)
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[800] : Colors.grey[100],
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: isDark ? Colors.grey[700]! : Colors.grey[300]!,
                width: 1,
              ),
            ),
            child: Text(
              rangeText,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
          ),
        if (hasOtherPages) ...[
          const SizedBox(width: 4),
          _arrow(
            isDark: isDark,
            icon: HugeIcons.strokeRoundedArrowLeft01,
            enabled: hasPrevious,
            onTap: onPrevious,
          ),
          _arrow(
            isDark: isDark,
            icon: HugeIcons.strokeRoundedArrowRight01,
            enabled: hasNext,
            onTap: onNext,
          ),
        ],
      ],
    );
  }

  /// Builds one 32x36 arrow button, greyed out and inert unless [enabled].
  Widget _arrow({
    required bool isDark,
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final color = enabled
        ? (isDark ? Colors.white : Colors.black87)
        : (isDark ? Colors.grey[600] : Colors.grey[400]);
    return SizedBox(
      width: 32,
      height: 36,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? onTap : null,
          child: Center(child: Icon(icon, size: 20, color: color)),
        ),
      ),
    );
  }
}
