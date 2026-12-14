import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../widgets/item_avatar.dart';
import '../widgets/ui_kit.dart';

class ItemOptionsScreen extends StatefulWidget {
  final MenuItem item;
  final CartItem? existing;

  const ItemOptionsScreen({super.key, required this.item, this.existing});

  static Future<CartItem?> open(BuildContext context, MenuItem item, {CartItem? existing}) {
    return Navigator.of(context).push<CartItem>(MaterialPageRoute(
      builder: (_) => ItemOptionsScreen(item: item, existing: existing),
    ));
  }

  @override
  State<ItemOptionsScreen> createState() => _ItemOptionsScreenState();
}

class _ItemOptionsScreenState extends State<ItemOptionsScreen> {
  static const _quickNotes = [
    'Less spicy',
    'Extra spicy',
    'No onion',
    'Well done',
    'Sauce on side',
    'Cut in 8',
  ];

  final Map<int, Set<int>> _selected = {};

  /// The chosen size id, for products with sizes. Not chosen for the server:
  /// a wrong size is a wrong bill.
  int? _sizeId;
  late int _qty;
  String? _error;
  late final TextEditingController _noteCtrl;

  MenuItem get _item => widget.item;

  @override
  void initState() {
    super.initState();
    for (final g in _item.modifierGroups) {
      _selected[g.id] = {};
    }
    final ex = widget.existing;
    final liveSizes = _item.availableSizes;
    _sizeId = ex?.size?.id ?? (liveSizes.length == 1 ? liveSizes.single.id : null);
    if (ex != null) {
      for (final m in ex.modifiers) {
        for (final g in _item.modifierGroups) {
          if (g.options.any((o) => o.id == m.id)) _selected[g.id]!.add(m.id);
        }
      }
    } else {
      for (final g in _item.modifierGroups) {
        if (g.isSingle && g.minSelect > 0 && g.availableOptions.isNotEmpty) {
          _selected[g.id]!.add(g.availableOptions.first.id);
        }
      }
    }
    _qty = ex?.quantity ?? 1;
    _noteCtrl = TextEditingController(text: ex?.note ?? '');
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  List<ModifierOption> get _selectedOptions => [
    for (final g in _item.modifierGroups)
      for (final o in g.options)
        if (_selected[g.id]!.contains(o.id)) o,
  ];

  ItemSize? get _size => _item.sizes.where((x) => x.id == _sizeId).firstOrNull;

  double get _basePrice => _size?.price ?? (_item.hasSizes ? 0 : _item.price);

  double get _total =>
      (_basePrice + _selectedOptions.fold(0.0, (s, o) => s + o.price)) * _qty;

  String? get _validationError {
    if (_item.hasSizes && _size == null) return 'Select a size';
    for (final g in _item.modifierGroups) {
      if (_selected[g.id]!.length < g.minSelect) return 'Select ${g.name}';
    }
    return null;
  }

  void _toggle(ModifierGroup g, ModifierOption o) {
    final chosen = _selected[g.id]!;
    setState(() {
      _error = null;
      if (g.isSingle) {
        chosen
          ..clear()
          ..add(o.id);
      } else if (chosen.contains(o.id)) {
        chosen.remove(o.id);
      } else if (chosen.length < g.maxSelect) {
        chosen.add(o.id);
      } else {
        _error = '${g.name}: select up to ${g.maxSelect}';
      }
    });
  }

  void _addQuickNote(String n) {
    final cur = _noteCtrl.text.trim();
    if (cur.toLowerCase().contains(n.toLowerCase())) return;
    setState(() => _noteCtrl.text = cur.isEmpty ? n : '$cur, $n');
  }

  void _submit() {
    final err = _validationError;
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.of(context).pop(CartItem(
      item: _item,
      size: _size,
      modifiers: _selectedOptions,
      quantity: _qty,
      note: _noteCtrl.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final quantityButtonStyle = IconButton.styleFrom(
      minimumSize: const Size.square(AppDimensions.minTouchTarget),
    );

    return Scaffold(
      bottomNavigationBar: keyboardOpen
          ? null
          : SafeArea(
              top: false,
              minimum: const EdgeInsets.all(AppDimensions.screenPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_error case final message?) ...[
                    NoteBanner(text: message, type: NoteType.error),
                    const SizedBox(height: 8),
                  ],
                  PrimaryButton(
                    label: widget.existing == null
                        ? 'Add $_qty to order · ${rs(_total)}'
                        : 'Update · ${rs(_total)}',
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              title: _item.name,
              subtitle: widget.existing == null
                  ? 'Customize your item'
                  : 'Edit item',
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(AppDimensions.screenPadding),
                children: [
                  InfoCard(
                    child: Row(
                      children: [
                        ItemAvatar(item: _item, width: 48, height: 48),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _item.hasSizes
                                ? (_size == null ? 'from ${rs(_item.startingPrice)}' : '${_size!.name} · ${rs(_size!.price)}')
                                : rs(_item.price),
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_item.hasSizes) ...[
                    const SizedBox(height: 12),
                    InfoCard(
                      key: const ValueKey('size-picker'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Size', style: theme.textTheme.titleMedium),
                          Text('Required · select 1', style: theme.textTheme.bodySmall),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final size in _item.availableSizes)
                                Pill(
                                  key: ValueKey('size-${size.id}'),
                                  label: '${size.name} · ${rs(size.price)}',
                                  selected: _sizeId == size.id,
                                  onTap: () => setState(() {
                                    _sizeId = size.id;
                                    _error = null;
                                  }),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  for (final group in _item.modifierGroups) ...[
                    const SizedBox(height: 12),
                    InfoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(group.name, style: theme.textTheme.titleMedium),
                          Text(
                            group.minSelect > 0
                                ? 'Required · select ${group.minSelect}–${group.maxSelect}'
                                : 'Optional · select up to ${group.maxSelect}',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final option in group.availableOptions)
                                Pill(
                                  label: '${option.name}'
                                      '${option.price > 0 ? ' +${rs(option.price)}' : ''}',
                                  selected: _selected[group.id]!.contains(option.id),
                                  onTap: () => _toggle(group, option),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  InfoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Special instructions', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final note in _quickNotes)
                              Pill(
                                label: note,
                                selected: false,
                                onTap: () => _addQuickNote(note),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _noteCtrl,
                          maxLength: 100,
                          minLines: 1,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Kitchen note',
                            hintText: 'e.g. no onion, extra sauce',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  InfoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Quantity', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            IconButton.outlined(
                              style: quantityButtonStyle,
                              tooltip: 'Decrease quantity',
                              onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                              icon: const Icon(Icons.remove),
                            ),
                            Semantics(
                              liveRegion: true,
                              label: 'Quantity: $_qty',
                              child: ExcludeSemantics(
                                child: Text('$_qty', style: theme.textTheme.titleMedium),
                              ),
                            ),
                            IconButton.outlined(
                              style: quantityButtonStyle,
                              tooltip: 'Increase quantity',
                              onPressed: () => setState(() => _qty++),
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
