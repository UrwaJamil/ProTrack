import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'search_screen.dart';

/// Global Search, both roles (opened from the app bar's magnifier).
const searchPath = '/search';

/// `/search` (optionally `?q=…` to start with a query, e.g. the dev
/// preview), with a short fade instead of the platform slide.
GoRoute searchRoute() => GoRoute(
  path: searchPath,
  pageBuilder: (context, state) => CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 180),
    reverseTransitionDuration: const Duration(milliseconds: 150),
    child: SearchScreen(initialQuery: state.uri.queryParameters['q'] ?? ''),
    transitionsBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  ),
);
