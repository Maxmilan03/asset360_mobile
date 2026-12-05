import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:asset360_mobile/app/router/routes.dart';
import 'package:asset360_mobile/app/theme/app_colors.dart';
import 'package:asset360_mobile/app/theme/app_text.dart';
import 'package:asset360_mobile/core/asset_labels.dart';
import 'package:asset360_mobile/core/widgets/widgets.dart';
import 'package:asset360_mobile/data/repositories/live_assets_repository.dart';
import 'package:asset360_mobile/data/repositories/sub_assets_repository.dart';
import 'package:asset360_mobile/features/assets/live/live_detail_common.dart' show blankToNull;
import 'package:asset360_mobile/features/assets/live/live_list_logic.dart';
import 'package:asset360_mobile/features/assets/live/live_sub_assets.dart';

/// One server asset in the live list: photo, NAME (title), code / tag, location, category / type, criticality, status and
/// a favorite star (device only). An asset with sub assets (Asset Hierarchy, loaded once per session by
/// [subAssetIndexProvider], matched by `assetRegistrationId`) gets a "N sub assets ▾" chip in the card (its own tap: the
/// card's tap still opens the asset) that opens the shared [SubAssetPanel] under the card: LED / Locate act on THIS asset
/// (the parent), which must have a tag.
class LiveAssetRow extends ConsumerStatefulWidget {
  const LiveAssetRow({super.key, required this.item});

  final AssetListItem item;

  @override
  ConsumerState<LiveAssetRow> createState() => _LiveAssetRowState();
}

class _LiveAssetRowState extends ConsumerState<LiveAssetRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final index = ref.watch(subAssetIndexProvider).value;
    final subs = index?.forAsset(assetRegistrationId: item.assetRegistrationId, assetTag: item.assetTag) ?? const [];
    // An item that is itself an Asset with a tag gets "Sub asset of <parent name>" (the web's list note).
    final note = index?.parentNote(assetRegistrationId: item.assetRegistrationId, assetTag: item.assetTag);
    final parent = (assetId: item.assetRegistrationId, assetTag: item.assetTag, name: item.assetName);
    final parentName = assetTitle(name: item.assetName, code: item.assetTag, id: item.assetRegistrationId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tile(
          context,
          ref,
          chip: subs.isEmpty
              ? null
              : Align(
                  alignment: Alignment.centerLeft,
                  child: SubAssetChip(
                    key: ValueKey('sub-toggle-${item.assetRegistrationId}'),
                    count: subs.length,
                    open: _open,
                    onTap: () => setState(() => _open = !_open),
                  ),
                ),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 8, 2),
            child: Text(note, key: ValueKey('sub-note-${item.assetRegistrationId}'), style: AppText.caption),
          ),
        if (subs.isNotEmpty && _open)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: _SubPanel(subs: subs, parent: parent, parentName: parentName),
          ),
      ],
    );
  }

  Widget _tile(BuildContext context, WidgetRef ref, {Widget? chip}) {
    final item = widget.item;
    final id = item.assetRegistrationId;
    final favorite = ref.watch(liveFavoritesProvider.select((s) => s.contains(id)));
    final kind = [item.category, item.assetType].nonNulls.where((s) => s.isNotEmpty).join(' / ');
    final criticality = item.criticality;
    return AssetListTile(
      title: assetTitle(name: item.assetName, code: item.assetTag, id: id),
      // Name is the title; the code / tag (else the id) is the small grey line under it.
      subtitle: blankToNull(item.assetName) == null ? null : (blankToNull(item.assetTag) ?? id),
      location: locationLine(item),
      imagePath: item.imageUrl,
      details: [
        if (kind.isNotEmpty || criticality != null)
          Row(
            children: [
              if (kind.isNotEmpty) Flexible(flex: 3, child: TagLabel(kind, icon: Icons.category_outlined)),
              if (criticality != null) ...[
                const SizedBox(width: 6),
                Flexible(flex: 2, child: _CriticalityLabel(criticality)),
              ],
            ],
          ),
        ?chip,
      ],
      trailingTop: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (item.status != null) AssetStatusChip(item.status!),
          const SizedBox(height: 6),
          Tooltip(
            message: favorite ? 'Remove from favorites' : 'Add to favorites',
            child: InkResponse(
              radius: 20,
              onTap: () {
                ref.read(liveFavoritesProvider.notifier).toggle(id);
                context.showSnack(favorite ? 'Removed from Favorites' : 'Added to Favorites');
              },
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  favorite ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 24,
                  color: favorite ? AppColors.amber : AppColors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
      onTap: () => context.push(Routes.assetDetail(id)),
    );
  }
}

/// The shared sub-asset panel under a list card. The PARENT's tag is checked (Tag Management) when the panel opens:
/// none = "No tag linked" and LED / Locate off.
class _SubPanel extends ConsumerWidget {
  const _SubPanel({required this.subs, required this.parent, required this.parentName});

  final List<HierarchyItem> subs;
  final ParentAsset parent;
  final String parentName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tag = ref.watch(parentTagProvider(parent));
    final state = switch (tag) {
      AsyncData(value: null) => SubAssetTagState.none,
      AsyncData() => SubAssetTagState.linked,
      // A failed check keeps the buttons on: the tap checks again and says what went wrong.
      AsyncError() => SubAssetTagState.linked,
      _ => SubAssetTagState.checking,
    };
    void act(ParentAction a, HierarchyItem sub) => LicenceGuard.tap(
      context,
      AppModule.tracking,
      () => openParentTracking(context, ref, parent, a, note: '${sub.name.isEmpty ? 'This sub asset' : sub.name} is on $parentName'),
    )?.call();
    return SubAssetPanel(
      key: ValueKey('sub-panel-${parent.assetId}'),
      subs: subs,
      parentName: parentName,
      showHeader: true,
      tagState: state,
      onLed: (s) => act(ParentAction.led, s),
      onLocate: (s) => act(ParentAction.locate, s),
    );
  }
}

/// Small coloured "⚠ High" label (criticality colours of asset_options).
class _CriticalityLabel extends StatelessWidget {
  const _CriticalityLabel(this.value);

  final String value;

  @override
  Widget build(BuildContext context) {
    final t = ChipTone.forAsset(value);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(color: t.background, borderRadius: BorderRadius.circular(5)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.warning_amber_rounded, size: 11, color: t.foreground),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(fontSize: 10.5, color: t.foreground, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
