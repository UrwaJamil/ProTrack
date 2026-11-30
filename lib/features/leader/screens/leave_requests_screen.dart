import 'package:flutter/material.dart';

import '../../leave/presentation/leave_management_body.dart';

/// Admin › Leave requests (`/leader/leave`): pushed from Home's "Approve
/// requests" (no longer a tab).
class LeaveRequestsScreen extends StatelessWidget {
  const LeaveRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Leave requests')),
      body: const LeaveManagementBody(),
    );
  }
}
