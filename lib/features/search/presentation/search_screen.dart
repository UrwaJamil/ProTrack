import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive.dart';
import '../../../core/widgets/home_filter_chip.dart';
import '../../auth/application/session_role_provider.dart';
import '../application/recent_searches.dart';
import '../application/search_engine.dart';
import '../application/search_providers.dart';
import 'widgets/search_empty_view.dart';
import 'widgets/search_results_view.dart';

/// How long typing must pause before results update.
const searchTypingDebounce = Duration(milliseconds: 250);

/// Global Search (`/search`, both roles): a field with the keyboard up,
/// the All / Projects / Tasks / People / Meetings / Chats chips, then
/// recent searches and quick searches (empty query) or grouped results.
/// Client-side over data the app already loads, so results follow the
/// same rules-checked reads as the rest of the app.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller;
  final _focus = FocusNode();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
    if (widget.initialQuery.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifier.setQuery(widget.initialQuery);
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  SearchRequestController get _notifier =>
      ref.read(searchRequestProvider.notifier);

  void _onChanged(String text) {
    setState(() {}); // the clear button
    _debounce?.cancel();
    _debounce = Timer(searchTypingDebounce, () {
      if (mounted) _notifier.setQuery(text);
    });
  }

  /// Runs [text] now (a recent search, or the keyboard's search key).
  void _runNow(String text) {
    _debounce?.cancel();
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {});
    _notifier.setQuery(text);
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() {});
    _notifier.clear();
    _focus.requestFocus();
  }

  /// Saves the typed query (if any), then opens [path].
  void _open(String path) {
    final q = _controller.text.trim();
    if (q.isNotEmpty) ref.read(recentSearchesProvider.notifier).add(q);
    context.push(path);
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(
        ref.read(isAdminSessionProvider)
            ? '/leader/projects'
            : '/member/projects',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = ref.watch(searchRequestProvider);
    return Scaffold(
      body: SafeArea(
        child: CenteredContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SearchBar(
                controller: _controller,
                focusNode: _focus,
                onBack: _close,
                onChanged: _onChanged,
                onClear: _clear,
                onSubmitted: (text) {
                  _runNow(text);
                  ref.read(recentSearchesProvider.notifier).add(text);
                },
              ),
              _FilterChips(
                selected: request.filter,
                onSelected: _notifier.setFilter,
              ),
              Expanded(
                child: request.isEmpty
                    ? SearchEmptyView(
                        onRecent: _runNow,
                        onPreset: (p) {
                          _debounce?.cancel();
                          _controller.clear();
                          setState(() {});
                          _notifier.runPreset(p);
                          _focus.unfocus();
                        },
                      )
                    : SearchResultsView(
                        request: request,
                        onOpen: _open,
                        onShowAll: (kind) =>
                            _notifier.setFilter(SearchFilter.of(kind)),
                        onClearPreset: _clear,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Back arrow + rounded field (hint, clear button), keyboard up.
class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.focusNode,
    required this.onBack,
    required this.onChanged,
    required this.onClear,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onBack;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(999);
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: c, width: w),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 16, 0),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('search-back'),
            tooltip: 'Back',
            icon: const BackButtonIcon(),
            onPressed: onBack,
          ),
          Expanded(
            child: TextField(
              key: const ValueKey('search-field'),
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              decoration: InputDecoration(
                hintText: 'Search projects, tasks, people, meetings, chats',
                hintMaxLines: 1,
                isDense: true,
                filled: true,
                fillColor: colors.surface,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: controller.text.isEmpty
                    ? null
                    : IconButton(
                        key: const ValueKey('search-clear'),
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close),
                        onPressed: onClear,
                      ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: border(colors.outline, 1),
                enabledBorder: border(colors.outline, 1),
                focusedBorder: border(colors.secondary, 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// All, Projects, Tasks, People, Meetings, Chats (single select, the Home
/// chip style).
class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onSelected});

  final SearchFilter selected;
  final ValueChanged<SearchFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const ValueKey('search-filter-chips'),
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          for (final f in SearchFilter.values) ...[
            HomeFilterChip(
              key: ValueKey('search-chip-${f.name}'),
              label: f.label,
              selected: f == selected,
              onTap: () => onSelected(f),
            ),
            if (f != SearchFilter.values.last) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}
