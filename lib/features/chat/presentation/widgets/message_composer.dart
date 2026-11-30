import 'package:flutter/material.dart';

import '../../data/chat_message.dart';

/// The text field and Send button at the bottom of a conversation. Send is
/// disabled while the (trimmed) text is empty or too long, or while
/// [sending]. [onSend] gets the trimmed text and returns whether it was
/// sent; the field is cleared only then.
class MessageComposer extends StatefulWidget {
  const MessageComposer({
    super.key,
    required this.onSend,
    this.sending = false,
  });

  final Future<bool> Function(String text) onSend;
  final bool sending;

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _text => normalizeMessageText(_controller.text);

  bool get _tooLong => _text.length > maxMessageLength;

  bool get _canSend =>
      !widget.sending && validateMessageText(_text) == null;

  Future<void> _send() async {
    if (!_canSend) return;
    if (await widget.onSend(_text) && mounted) _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('chat-composer'),
                  controller: _controller,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: 'Type a message…',
                    errorText: _tooLong
                        ? 'At most $maxMessageLength characters '
                              '(${_text.length})'
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Send',
                onPressed: _canSend ? _send : null,
                icon: widget.sending
                    ? SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.onSurfaceVariant,
                        ),
                      )
                    : const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
