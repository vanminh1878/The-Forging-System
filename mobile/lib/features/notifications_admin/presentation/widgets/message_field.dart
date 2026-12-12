import 'package:flutter/material.dart';

import '../../../../core/widgets/hvp_text_field.dart';

/// Title or body field of a notification form. It has its own [Form], so it is
/// checked when it loses focus and on every keystroke once it shows an error,
/// but not while it is first being typed.
class MessageField extends StatefulWidget {
  const MessageField({
    super.key,
    required this.formKey,
    required this.label,
    required this.controller,
    required this.focusNode,
    required this.validator,
    required this.maxLength,
    this.maxLines = 1,
    this.autofocus = false,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
  });

  final GlobalKey<FormState> formKey;
  final String label;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String? Function(String?) validator;
  final int maxLength;
  final int maxLines;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<MessageField> createState() => _MessageFieldState();
}

class _MessageFieldState extends State<MessageField> {
  bool _showsError = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (widget.focusNode.hasFocus) return;
    final form = widget.formKey.currentState;
    if (form != null) _showsError = !form.validate();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: widget.formKey,
      child: HvpTextField(
        label: widget.label,
        controller: widget.controller,
        focusNode: widget.focusNode,
        required: true,
        maxLength: widget.maxLength,
        maxLines: widget.maxLines,
        autofocus: widget.autofocus,
        textInputAction: widget.textInputAction,
        textCapitalization: TextCapitalization.sentences,
        helper: '${widget.controller.text.length}/${widget.maxLength}',
        validator: (value) {
          final error = widget.validator(value);
          _showsError = error != null;
          return error;
        },
        onChanged: (value) {
          if (_showsError) widget.formKey.currentState?.validate();
          setState(() {});
          widget.onChanged?.call(value);
        },
        onSubmitted: widget.onSubmitted,
      ),
    );
  }
}
