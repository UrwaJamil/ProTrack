import 'package:flutter/material.dart';

import '../../team/presentation/team_body.dart';

/// Admin › Team, pushed from the Profile tab (not a nav tab).
class TeamMembersScreen extends StatelessWidget {
  const TeamMembersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Team members')),
      body: const TeamBody(),
    );
  }
}
