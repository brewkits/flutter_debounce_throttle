import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
// Needed for TextField. See callback_widgets.dart for why this is not
// package:material_ui yet.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A [TextField] that calls [onChanged] once the user stops typing.
///
/// Use it to filter a list or validate input:
///
/// ```dart
/// DebouncedTextField(
///   onChanged: (text) => setState(() => _filter = text),
///   decoration: const InputDecoration(labelText: 'Filter'),
/// )
/// ```
///
/// For a search that calls an API, use `DebouncedQueryBuilder`. It also ignores
/// answers that arrive out of order, which a debounce alone cannot do.
///
/// - Submitting does not wait: a pending [onChanged] runs just before
///   [onSubmitted].
/// - As with [TextField], [onChanged] is only for edits by the user, not for
///   changes made through [controller].
/// - A pending call is dropped when the widget is removed. To save text, also
///   save it when the user leaves the page.
///
/// Need an option of [TextField] that is missing here? Put a [TextField] in a
/// `DebouncedBuilder`.
class DebouncedTextField extends StatefulWidget {
  const DebouncedTextField({
    super.key,
    required this.onChanged,
    this.duration,
    this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.style,
    this.textAlign = TextAlign.start,
    this.autofocus = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.obscureText = false,
    this.readOnly = false,
    this.enabled,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.inputFormatters,
    this.autofillHints,
    this.onEditingComplete,
    this.onSubmitted,
    this.onTap,
  });

  /// Called with the current text after [duration] without typing.
  final ValueChanged<String>? onChanged;

  /// How long to wait after the last edit. Defaults to
  /// [Debouncer.defaultDuration].
  final Duration? duration;

  /// Passed to the [TextField], like all options below. You dispose it.
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final InputDecoration? decoration;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final TextStyle? style;
  final TextAlign textAlign;
  final bool autofocus;
  final bool autocorrect;
  final bool enableSuggestions;
  final bool obscureText;
  final bool readOnly;
  final bool? enabled;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final VoidCallback? onEditingComplete;

  /// Called when the user submits, after a pending [onChanged].
  final ValueChanged<String>? onSubmitted;
  final GestureTapCallback? onTap;

  @override
  State<DebouncedTextField> createState() => _DebouncedTextFieldState();
}

class _DebouncedTextFieldState extends State<DebouncedTextField> {
  late final _debouncer = Debouncer(duration: widget.duration);
  String _text = '';

  @override
  void didUpdateWidget(DebouncedTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _debouncer.duration = widget.duration ?? Debouncer.defaultDuration;
    }
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  void _handleChanged(String text) {
    _text = text;
    _debouncer(_notify);
  }

  void _handleSubmitted(String text) {
    if (_debouncer.isPending) _debouncer.flush(_notify);
    widget.onSubmitted?.call(text);
  }

  // Reads the widget and the text now, not when the user typed: both may have
  // changed while waiting, for example through controller.clear().
  void _notify() => widget.onChanged?.call(widget.controller?.text ?? _text);

  @override
  Widget build(BuildContext context) => TextField(
        onChanged: _handleChanged,
        onSubmitted: _handleSubmitted,
        controller: widget.controller,
        focusNode: widget.focusNode,
        decoration: widget.decoration,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        textCapitalization: widget.textCapitalization,
        style: widget.style,
        textAlign: widget.textAlign,
        autofocus: widget.autofocus,
        autocorrect: widget.autocorrect,
        enableSuggestions: widget.enableSuggestions,
        obscureText: widget.obscureText,
        readOnly: widget.readOnly,
        enabled: widget.enabled,
        maxLines: widget.maxLines,
        minLines: widget.minLines,
        maxLength: widget.maxLength,
        inputFormatters: widget.inputFormatters,
        autofillHints: widget.autofillHints,
        onEditingComplete: widget.onEditingComplete,
        onTap: widget.onTap,
      );
}
