import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/project.dart';
import '../../../auth/application/session_role_provider.dart';
import '../project_ui_actions.dart';
import 'delete_project_dialog.dart';

/// Edit-mode only: Archive / Restore and the destructive Delete link
/// (Admin accounts only; deletes the project with all its tasks).
class ProjectDangerZone extends ConsumerStatefulWidget {
  const ProjectDangerZone({super.key, required this.project});

  final Project project;

  @override
  ConsumerState<ProjectDangerZone> createState() => _ProjectDangerZoneState();
}

class _ProjectDangerZoneState extends ConsumerState<ProjectDangerZone> {
  bool _busy = false;

  Future<void> _toggleArchive() async {
    setState(() => _busy = true);
    final ok = await toggleProjectArchived(context, ref, widget.project);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && !widget.project.isArchived) context.pop();
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    final deleted = await deleteProjectFlow(context, ref, widget.project);
    if (!mounted) return;
    setState(() => _busy = false);
    if (deleted) context.go('/leader/projects');
  }

  @override
  Widget build(BuildContext context) {
    final archived = widget.project.isArchived;
    final error = Theme.of(context).colorScheme.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A completed project is reopened first (no completed → archived).
        if (!widget.project.isCompleted) ...[
          OutlinedButton.icon(
            onPressed: _busy ? null : _toggleArchive,
            icon: Icon(
              archived ? Icons.unarchive_outlined : Icons.inventory_2_outlined,
            ),
            label: Text(archived ? 'Restore Project' : 'Archive Project'),
          ),
          const SizedBox(height: 8),
        ],
        // Only an Admin account may delete (the rules check the same).
        if (ref.watch(isAdminSessionProvider))
          Center(
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: error),
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete Project'),
            ),
          ),
      ],
    );
  }
}
