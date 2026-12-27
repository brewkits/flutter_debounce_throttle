// TextField controllers with debounce support.

import 'package:flutter/widgets.dart';
import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';

/// TextField controller with debounce (default 300ms).
///
/// **Example:**
/// ```dart
/// class _State extends State {
///   final _controller = DebouncedTextController(
///     onChanged: (text) => searchApi(text),
///   );
///
///   @override
///   void dispose() {
///     _controller.dispose();
///     super.dispose();
///   }
///
///   @override
///   Widget build(context) => TextField(controller: _controller.textController);
/// }
/// ```
class DebouncedTextController {
  final TextEditingController textController;
  final void Function(String value) onChanged;
  final Duration? duration;
  final bool _isExternalController;

  late final Debouncer _debouncer;
  String _previousValue = '';
  late String _lastSeenValue;
  bool _shouldForceNextTrigger = false;

  DebouncedTextController({
    required this.onChanged,
    this.duration,
    TextEditingController? controller,
    String? initialValue,
  })  : assert(
          controller == null || initialValue == null,
          'Cannot provide both controller and initialValue.',
        ),
        textController =
            controller ?? TextEditingController(text: initialValue),
        _isExternalController = controller != null {
    _previousValue = _lastSeenValue = textController.text;
    _debouncer = Debouncer(duration: duration);
    textController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final currentValue = textController.text;
    // Selection and composing changes notify listeners too.
    final textChanged = currentValue != _lastSeenValue;
    _lastSeenValue = currentValue;

    if (_shouldForceNextTrigger ||
        (textChanged && currentValue != _previousValue)) {
      _shouldForceNextTrigger = false;
      _debouncer.call(() {
        onChanged(currentValue);
        _previousValue = currentValue;
      });
    } else if (textChanged) {
      // Back to the value already reported: a pending call would be stale.
      _debouncer.cancel();
    }
  }

  String get text => textController.text;

  /// Sets text. [triggerCallback] forces onChanged even if value unchanged.
  void setText(String value, {bool triggerCallback = false}) {
    if (triggerCallback) {
      _shouldForceNextTrigger = true;
    }
    _previousValue = value;
    textController.text = value;
    // Setting an unchanged value does not notify, so do not carry this over.
    _shouldForceNextTrigger = false;
  }

  void clear({bool triggerCallback = true}) {
    setText('', triggerCallback: triggerCallback);
  }

  void cancel() {
    _debouncer.cancel();
  }

  void flush() {
    _previousValue = textController.text;
    _debouncer.flush(() => onChanged(textController.text));
  }

  void dispose() {
    textController.removeListener(_onTextChanged);
    if (!_isExternalController) {
      textController.dispose();
    }
    _debouncer.dispose();
  }
}

/// Enhanced debounced text controller with loading/error state for async operations.
///
/// **Example:**
/// ```dart
/// class _State extends State {
///   late final _controller = AsyncDebouncedTextController<List<User>>(
///     onChanged: (text) async => await searchApi(text),
///     onSuccess: (results) {
///       if (!mounted) return;
///       setState(() => _searchResults = results);
///     },
///     onError: (error, stack) {
///       if (!mounted) return;
///       showSnackBar('Error: $error');
///     },
///     onLoadingChanged: (isLoading) {
///       if (!mounted) return;
///       setState(() => _isSearching = isLoading);
///     },
///   );
///
///   @override
///   void dispose() {
///     _controller.dispose();
///     super.dispose();
///   }
///
///   @override
///   Widget build(context) => TextField(
///     controller: _controller.textController,
///     decoration: InputDecoration(
///       suffixIcon: _isSearching ? CircularProgressIndicator() : Icon(Icons.search),
///     ),
///   );
/// }
/// ```
class AsyncDebouncedTextController<T> {
  final TextEditingController textController;
  final Future<T> Function(String value) onChanged;
  final void Function(T result)? onSuccess;
  final void Function(Object error, StackTrace stackTrace)? onError;
  final void Function(bool isLoading)? onLoadingChanged;
  final Duration? duration;
  final bool _isExternalController;

  late final AsyncDebouncer _debouncer;
  String _previousValue = '';
  late String _lastSeenValue;
  bool _shouldForceNextTrigger = false;
  bool _isLoading = false;

  AsyncDebouncedTextController({
    required this.onChanged,
    this.onSuccess,
    this.onError,
    this.onLoadingChanged,
    this.duration,
    TextEditingController? controller,
    String? initialValue,
  })  : assert(
          controller == null || initialValue == null,
          'Cannot provide both controller and initialValue.',
        ),
        textController =
            controller ?? TextEditingController(text: initialValue),
        _isExternalController = controller != null {
    _previousValue = _lastSeenValue = textController.text;
    _debouncer = AsyncDebouncer(duration: duration);
    textController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final currentValue = textController.text;
    // Selection and composing changes notify listeners too.
    final textChanged = currentValue != _lastSeenValue;
    _lastSeenValue = currentValue;

    if (_shouldForceNextTrigger ||
        (textChanged && currentValue != _previousValue)) {
      _shouldForceNextTrigger = false;
      _executeAsync(currentValue);
    } else if (textChanged) {
      // Back to the value already reported: a pending call would be stale.
      cancel();
    }
  }

  Future<void> _executeAsync(String value) async {
    _setLoadingState(true);

    try {
      final result = await _debouncer.call(() => onChanged(value));

      // Cancelled calls keep the loading state: a newer call owns it now.
      if (result.isSuccess) {
        _setLoadingState(false);
        onSuccess?.call(result.value as T);
        _previousValue = value;
      }
    } catch (error, stackTrace) {
      _setLoadingState(false);
      // Without a handler it is an uncaught error, not a silent one.
      if (onError == null) rethrow;
      onError!(error, stackTrace);
    }
  }

  void _setLoadingState(bool isLoading) {
    if (_isLoading != isLoading) {
      _isLoading = isLoading;
      onLoadingChanged?.call(isLoading);
    }
  }

  String get text => textController.text;
  bool get isLoading => _isLoading;

  void setText(String value, {bool triggerCallback = false}) {
    if (triggerCallback) {
      _shouldForceNextTrigger = true;
    }
    _previousValue = value;
    textController.text = value;
    // Setting an unchanged value does not notify, so do not carry this over.
    _shouldForceNextTrigger = false;
  }

  void clear({bool triggerCallback = true}) {
    setText('', triggerCallback: triggerCallback);
  }

  void cancel() {
    _debouncer.cancel();
    _setLoadingState(false);
  }

  void dispose() {
    textController.removeListener(_onTextChanged);
    if (!_isExternalController) {
      textController.dispose();
    }
    _debouncer.dispose();
  }
}
