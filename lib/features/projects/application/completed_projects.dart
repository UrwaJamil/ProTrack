import 'project_filters.dart';

/// The "N active" count next to the Projects heading: active and not
/// overdue (the Active chip).
int activeCount(Map<ProjectFilter, int> counts) =>
    counts[ProjectFilter.active] ?? 0;
