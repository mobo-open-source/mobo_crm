import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../utils/app_theme.dart';

/// "N Active" pill on the filter bar above a list/kanban view: solid black
/// with white text, inverted (white with black text) in dark mode so it
/// doesn't vanish into the dark scaffold. The twin of [GroupByPill].
class ActiveFiltersBadge extends StatelessWidget {
  /// Number of active filters shown before the "Active" caption.
  final int count;

  const ActiveFiltersBadge({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark ? Colors.black : Colors.white;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.white : Colors.black,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: foreground,
            ),
          ),
          const SizedBox(width: 5),
          Text('Active', style: TextStyle(fontSize: 12, color: foreground)),
        ],
      ),
    );
  }
}

/// Group-by indicator pill: the same black (white in dark mode) as
/// [ActiveFiltersBadge], with a layer icon and the truncated field name.
class GroupByPill extends StatelessWidget {
  /// Group-by field name shown next to the layer icon; truncated with an ellipsis past 90px.
  final String label;

  const GroupByPill({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark ? Colors.black : Colors.white;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.white : Colors.black,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(HugeIcons.strokeRoundedLayer, size: 14, color: foreground),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 90),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: foreground,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// The left side of a list's filter bar: "No filters applied" when nothing
/// narrows the list, otherwise the [ActiveFiltersBadge] and [GroupByPill]
/// side by side.
class FilterStatusPills extends StatelessWidget {
  /// Number of filters currently applied; zero hides the badge.
  final int filterCount;

  /// The group-by field's display name, or null when the list isn't grouped.
  final String? groupByLabel;

  const FilterStatusPills({
    super.key,
    required this.filterCount,
    this.groupByLabel,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasFilter = filterCount > 0;
    final hasGroup = groupByLabel != null && groupByLabel!.trim().isNotEmpty;

    if (!hasFilter && !hasGroup) {
      return Text(
        'No filters applied',
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          color: isDark
              ? Colors.white70
              : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
          fontWeight: FontWeight.w500,
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasFilter) ActiveFiltersBadge(count: filterCount),
          if (hasFilter && hasGroup) const SizedBox(width: 8),
          if (hasGroup) GroupByPill(label: groupByLabel!),
        ],
      ),
    );
  }
}
