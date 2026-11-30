import 'package:flutter/material.dart';

import '../../../../core/widgets/labeled_field.dart';
import '../../application/meeting_validation.dart';
import '../../data/meeting.dart';

/// The form's optional meeting link. Agenda and location aren't asked for
/// any more (older meetings keep theirs; an edit passes them through).
class MeetingDetailsFields extends StatelessWidget {
  const MeetingDetailsFields({
    super.key,
    required this.link,
    this.enabled = true,
  });

  final TextEditingController link;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: 'Meeting link (optional)',
      child: TextFormField(
        controller: link,
        enabled: enabled,
        keyboardType: TextInputType.url,
        maxLength: meetingLinkMaxLength,
        decoration: const InputDecoration(
          hintText: 'https://meet.example.com/abc',
          prefixIcon: Icon(Icons.link),
          counterText: '',
        ),
        validator: validateMeetingLink,
      ),
    );
  }
}
