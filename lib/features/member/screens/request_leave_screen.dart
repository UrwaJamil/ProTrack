import 'package:flutter/material.dart';

import '../../leave/presentation/leave_overview_body.dart';

/// Member › My leaves (`/member/leave`): balance and my requests, pushed
/// from Home's "My leaves" (no longer a tab).
class RequestLeaveScreen extends StatelessWidget {
  const RequestLeaveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My leaves')),
      body: const LeaveOverviewBody(),
    );
  }
}
