import 'package:flutter/material.dart';

/// "3:00 PM" for the field (12-hour, no leading zero).
String formatTimeOfDay(TimeOfDay t) {
  final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
  return '$hour:${t.minute.toString().padLeft(2, '0')} '
      '${t.period == DayPeriod.am ? 'AM' : 'PM'}';
}

/// A read-only field that opens the time picker, the time-of-day partner
/// of `DateField`. Takes part in [Form] validation like any other field.
class TimeField extends StatefulWidget {
  const TimeField({
    super.key,
    required this.value,
    required this.onChanged,
    this.hint = 'Select a time',
    this.validator,
    this.enabled = true,
  });

  final TimeOfDay? value;
  final ValueChanged<TimeOfDay> onChanged;
  final String hint;
  final String? Function(TimeOfDay? value)? validator;
  final bool enabled;

  @override
  State<TimeField> createState() => _TimeFieldState();
}

class _TimeFieldState extends State<TimeField> {
  late final _controller = TextEditingController(text: _text(widget.value));

  static String _text(TimeOfDay? t) => t == null ? '' : formatTimeOfDay(t);

  @override
  void didUpdateWidget(TimeField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      // Setting the text notifies the enclosing Form, which must not be
      // marked dirty mid-build — sync once this frame is done.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.text = _text(widget.value);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: widget.value ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      readOnly: true,
      enabled: widget.enabled,
      onTap: _pick,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.schedule),
      ),
      validator: widget.validator == null
          ? null
          : (_) => widget.validator!(widget.value),
    );
  }
}
