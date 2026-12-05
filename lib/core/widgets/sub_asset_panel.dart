import 'package:flutter/material.dart';

import 'package:asset360_mobile/app/theme/app_colors.dart';
import 'package:asset360_mobile/app/theme/app_text.dart';
import 'package:asset360_mobile/data/api/assets/asset_hierarchy.dart' show HierarchyItem;
import 'package:asset360_mobile/data/tracking/sub_asset_locate.dart';

/// Sub assets under an asset row, as on the web (Locate popup and Asset List): a purple outlined "N sub assets ▾" chip
/// and, when it is open, an inline panel with "Search sub assets…" and one row per sub asset (name, "code · type", LED and
/// Locate). A sub asset has no tag of its own, so both buttons act on the PARENT: the screen passes [SubAssetPanel.onLed] /
/// [SubAssetPanel.onLocate] and says whether the parent has a tag ([SubAssetTagState]).

/// "1 sub asset ▾" / "3 sub assets ▴". Its own tap target: tapping it never reaches the row under it.
class SubAssetChip extends StatelessWidget {
  const SubAssetChip({super.key, required this.count, required this.open, required this.onTap});

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.primary;
    return Semantics(
      button: true,
      expanded: open,
      child: Material(
        color: open ? AppColors.primarySoft : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: color)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 3, 6, 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    subAssetCountText(count),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(color: color, fontWeight: FontWeight.w600),
                  ),
                ),
                Icon(open ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, size: 18, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Whether the PARENT has a tag: LED / Locate are off (and "No tag linked" is shown) without one.
enum SubAssetTagState { linked, checking, none }

/// The inline sub-asset panel. [highlighted] = ids of sub assets the screen's main search hit (tinted rows). Row keys:
/// `<keyPrefix>-asset-<id>`, `<keyPrefix>-led-<id>`, `<keyPrefix>-locate-<id>`; search `<keyPrefix>-search`.
class SubAssetPanel extends StatefulWidget {
  const SubAssetPanel({
    super.key,
    required this.subs,
    required this.parentName,
    required this.onLed,
    required this.onLocate,
    this.tagState = SubAssetTagState.linked,
    this.highlighted = const {},
    this.showHeader = false,
    this.keyPrefix = 'sub',
  });

  final List<HierarchyItem> subs;

  /// The asset the sub assets hang under (for "No tag linked to Trolley_01").
  final String parentName;
  final void Function(HierarchyItem sub) onLed, onLocate;
  final SubAssetTagState tagState;
  final Set<String> highlighted;

  /// "Sub assets  N" above the search (Asset List).
  final bool showHeader;
  final String keyPrefix;

  @override
  State<SubAssetPanel> createState() => _SubAssetPanelState();
}

class _SubAssetPanelState extends State<SubAssetPanel> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final shown = filterSubAssets(w.subs, _q);
    final enabled = w.tagState == SubAssetTagState.linked;
    return Container(
      key: ValueKey('${w.keyPrefix}-panel'),
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (w.showHeader) ...[
            Row(
              children: [
                Text('Sub assets', style: AppText.bodyStrong),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    '${w.subs.length}',
                    style: AppText.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: TextField(
              key: ValueKey('${w.keyPrefix}-search'),
              style: AppText.body.copyWith(fontSize: 13),
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'Search sub assets…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
                prefixIconConstraints: BoxConstraints(minWidth: 36, minHeight: 36),
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          if (w.tagState != SubAssetTagState.linked)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                w.tagState == SubAssetTagState.none
                    ? 'No tag linked to ${w.parentName}: LED and Locate are off.'
                    : 'Checking the tag of ${w.parentName}…',
                key: ValueKey('${w.keyPrefix}-tag-note'),
                style: AppText.caption,
              ),
            ),
          const SizedBox(height: 4),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('No sub asset matches "${_q.trim()}".', style: AppText.caption),
            )
          else
            for (final s in shown) _row(s, enabled),
        ],
      ),
    );
  }

  Widget _row(HierarchyItem s, bool enabled) {
    final w = widget;
    final meta = subAssetMeta(s);
    final hit = w.highlighted.contains(s.id);
    final off = w.tagState == SubAssetTagState.none ? 'No tag linked' : 'Checking the tag…';
    return Container(
      key: ValueKey('${w.keyPrefix}-asset-${s.id}'),
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.fromLTRB(8, 4, 0, 4),
      decoration: BoxDecoration(
        color: hit ? AppColors.primary.withValues(alpha: .10) : null,
        borderRadius: BorderRadius.circular(8),
        border: hit ? Border(left: BorderSide(color: AppColors.primary, width: 3)) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.name.isEmpty ? (s.assetTag ?? 'Sub asset') : s.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyStrong.copyWith(fontSize: 13.5),
                ),
                if (meta.isNotEmpty)
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(fontSize: 11.5),
                  ),
              ],
            ),
          ),
          _button(
            key: '${w.keyPrefix}-led-${s.id}',
            label: 'LED',
            icon: Icons.wb_twilight_rounded,
            tooltip: enabled ? "Blink / beep ${w.parentName}'s tag" : off,
            onPressed: enabled ? () => w.onLed(s) : null,
          ),
          _button(
            key: '${w.keyPrefix}-locate-${s.id}',
            label: 'Locate',
            icon: Icons.gps_fixed_rounded,
            tooltip: enabled ? 'Show ${w.parentName} on the map' : off,
            onPressed: enabled ? () => w.onLocate(s) : null,
          ),
        ],
      ),
    );
  }

  Widget _button({
    required String key,
    required String label,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: TextButton.icon(
        key: ValueKey(key),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: const Size(0, 34),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 15),
        label: Text(label, style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}
