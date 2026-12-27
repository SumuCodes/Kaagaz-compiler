import 'package:material_ui/material_ui.dart';

import '../../app/strings.dart';
import '../../models/location.dart';

class LocationSelection {
  const LocationSelection({required this.stateId, this.districtId});

  final String? stateId;
  final String? districtId;
}

class LocationFields extends StatefulWidget {
  const LocationFields({
    super.key,
    required this.states,
    required this.stateId,
    required this.districtId,
    required this.showErrors,
    required this.onChanged,
  });

  final List<StateInfo> states;
  final String? stateId;
  final String? districtId;
  final bool showErrors;
  final ValueChanged<LocationSelection> onChanged;

  @override
  State<LocationFields> createState() => _LocationFieldsState();
}

class _LocationFieldsState extends State<LocationFields> {
  late String? _stateId;
  late String? _districtId;

  @override
  void initState() {
    super.initState();
    _stateId = widget.states.any((state) => state.id == widget.stateId)
        ? widget.stateId
        : null;
    _districtId = _districtFor(_stateId, widget.districtId)?.id;
  }

  @override
  void didUpdateWidget(covariant LocationFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stateId != widget.stateId ||
        oldWidget.districtId != widget.districtId) {
      _stateId = widget.states.any((state) => state.id == widget.stateId)
          ? widget.stateId
          : null;
      _districtId = _districtFor(_stateId, widget.districtId)?.id;
    }
  }

  StateInfo? get _selectedState {
    for (final state in widget.states) {
      if (state.id == _stateId) return state;
    }
    return null;
  }

  DistrictInfo? _districtFor(String? stateId, String? districtId) {
    for (final state in widget.states) {
      if (state.id == stateId) return state.districtById(districtId);
    }
    return null;
  }

  void _update(LocationSelection selection) {
    widget.onChanged(selection);
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final state = _selectedState;
    final selectedDistrict = state?.districtById(_districtId);
    return Column(
      children: [
        SearchableSelect<StateInfo>(
          key: const ValueKey('state-picker'),
          selected: state,
          items: widget.states,
          title: tr(context, 'selectState'),
          hint: tr(context, 'selectState'),
          searchHint: tr(context, 'searchStates'),
          errorText: widget.showErrors && state == null
              ? tr(context, 'stateRequired')
              : null,
          labelBuilder: (item) => item.localizedName(locale),
          searchTextBuilder: (item) =>
              '${item.nameEn} ${item.nameHi} ${item.id}',
          onSelected: (value) {
            setState(() {
              _stateId = value.id;
              _districtId = null;
            });
            _update(LocationSelection(stateId: value.id));
          },
        ),
        const SizedBox(height: 14),
        SearchableSelect<DistrictInfo>(
          key: const ValueKey('district-picker'),
          selected: selectedDistrict,
          items: state?.districts ?? const [],
          title: tr(context, 'selectDistrict'),
          hint: tr(context, 'selectDistrict'),
          searchHint: tr(context, 'searchDistricts'),
          enabled: state != null,
          errorText:
              widget.showErrors && state != null && selectedDistrict == null
              ? tr(context, 'districtRequired')
              : null,
          labelBuilder: (item) => item.nameEn,
          searchTextBuilder: (item) => item.nameEn,
          onSelected: (value) {
            setState(() => _districtId = value.id);
            _update(LocationSelection(stateId: _stateId, districtId: value.id));
          },
        ),
      ],
    );
  }
}

class SearchableSelect<T> extends StatelessWidget {
  const SearchableSelect({
    super.key,
    required this.selected,
    required this.items,
    required this.title,
    required this.hint,
    required this.searchHint,
    required this.labelBuilder,
    required this.searchTextBuilder,
    required this.onSelected,
    this.enabled = true,
    this.errorText,
  });

  final T? selected;
  final List<T> items;
  final String title;
  final String hint;
  final String searchHint;
  final String Function(T) labelBuilder;
  final String Function(T) searchTextBuilder;
  final ValueChanged<T> onSelected;
  final bool enabled;
  final String? errorText;

  Future<void> _showPicker(BuildContext context) async {
    if (!enabled) return;
    final result = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SearchableSelectSheet<T>(
        title: title,
        searchHint: searchHint,
        emptyText: tr(context, 'noSearchResults'),
        items: items,
        labelBuilder: labelBuilder,
        searchTextBuilder: searchTextBuilder,
      ),
    );
    if (result != null) onSelected(result);
  }

  @override
  Widget build(BuildContext context) {
    final selectedItem = selected;
    return InkWell(
      onTap: enabled ? () => _showPicker(context) : null,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        isEmpty: selected == null,
        decoration: InputDecoration(
          labelText: selected == null ? null : title,
          hintText: hint,
          errorText: errorText,
          enabled: enabled,
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: Text(
          selectedItem == null ? hint : labelBuilder(selectedItem),
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: enabled ? null : Theme.of(context).disabledColor,
          ),
        ),
      ),
    );
  }
}

class _SearchableSelectSheet<T> extends StatefulWidget {
  const _SearchableSelectSheet({
    required this.title,
    required this.searchHint,
    required this.emptyText,
    required this.items,
    required this.labelBuilder,
    required this.searchTextBuilder,
  });

  final String title;
  final String searchHint;
  final String emptyText;
  final List<T> items;
  final String Function(T) labelBuilder;
  final String Function(T) searchTextBuilder;

  @override
  State<_SearchableSelectSheet<T>> createState() =>
      _SearchableSelectSheetState<T>();
}

class _SearchableSelectSheetState<T> extends State<_SearchableSelectSheet<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final matches = widget.items.where((item) {
      return widget
          .searchTextBuilder(item)
          .toLowerCase()
          .contains(_query.trim().toLowerCase());
    }).toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                autofocus: true,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: matches.isEmpty
                  ? Center(child: Text(widget.emptyText))
                  : ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final item = matches[index];
                        return ListTile(
                          title: Text(widget.labelBuilder(item)),
                          onTap: () => Navigator.of(context).pop(item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
