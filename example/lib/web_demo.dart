// Two bugs next to their fixes, against a simulated server.
//
// flutter run -d chrome -t lib/web_demo.dart
// flutter build web -t lib/web_demo.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';

void main() => runApp(const WebDemoApp());

class WebDemoApp extends StatelessWidget {
  const WebDemoApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'flutter_debounce_throttle',
    theme: ThemeData(colorSchemeSeed: const Color(0xFF02569B)),
    darkTheme: ThemeData(
      colorSchemeSeed: const Color(0xFF02569B),
      brightness: Brightness.dark,
    ),
    home: Scaffold(
      appBar: AppBar(title: const Text('flutter_debounce_throttle')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Section(
                  title: 'Pay twice',
                  hint: 'Tap each button several times. A payment takes 2 s.',
                  before: PayBefore(),
                  after: PayAfter(),
                ),
                SizedBox(height: 32),
                _Section(
                  title: 'Outdated search result',
                  hint:
                      'Type "da", wait half a second, then type "rt". '
                      'The server is slower for short queries.',
                  before: SearchBefore(),
                  after: SearchAfter(),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.hint,
    required this.before,
    required this.after,
  });

  final String title, hint;
  final Widget before, after;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget card(String label, Widget child) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, style: text.labelLarge),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
    final cards = [
      card('Timer or fixed throttle', before),
      card('This package', after),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: text.headlineSmall),
        Text(hint),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 600
              ? Column(children: cards)
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final c in cards) Expanded(child: c)],
                ),
        ),
      ],
    );
  }
}

Future<void> _pay() => Future<void>.delayed(const Duration(seconds: 2));

/// The shorter the query, the slower the answer.
Future<String> _search(String query) async {
  await Future<void>.delayed(
    Duration(milliseconds: query.length <= 2 ? 1500 : 300),
  );
  return query;
}

/// Blocks for 500 ms, but the payment takes longer.
class PayBefore extends StatefulWidget {
  const PayBefore({super.key});

  @override
  State<PayBefore> createState() => _PayBeforeState();
}

class _PayBeforeState extends State<PayBefore> {
  int _payments = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ThrottledBuilder(
        duration: const Duration(milliseconds: 500),
        builder: (context, throttle) => FilledButton(
          onPressed: throttle(() {
            setState(() => _payments++);
            unawaited(_pay());
          }),
          child: const Text('Pay'),
        ),
      ),
      const SizedBox(height: 12),
      Text('Payments sent: $_payments'),
    ],
  );
}

class PayAfter extends StatefulWidget {
  const PayAfter({super.key});

  @override
  State<PayAfter> createState() => _PayAfterState();
}

class _PayAfterState extends State<PayAfter> {
  int _payments = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      AsyncThrottledCallbackBuilder(
        onPressed: () {
          setState(() => _payments++);
          return _pay();
        },
        builder: (context, pay, isLoading) => FilledButton(
          onPressed: isLoading ? null : pay,
          child: Text(isLoading ? 'Paying...' : 'Pay'),
        ),
      ),
      const SizedBox(height: 12),
      Text('Payments sent: $_payments'),
    ],
  );
}

/// Debounced, but shows whichever answer arrives last.
class SearchBefore extends StatefulWidget {
  const SearchBefore({super.key});

  @override
  State<SearchBefore> createState() => _SearchBeforeState();
}

class _SearchBeforeState extends State<SearchBefore> {
  Timer? _timer;
  String _shown = '';

  void _onChanged(String text) {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 300), () async {
      final result = await _search(text);
      if (mounted) setState(() => _shown = result);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _SearchField(onChanged: _onChanged, shown: _shown, isLoading: false);
}

class SearchAfter extends StatefulWidget {
  const SearchAfter({super.key});

  @override
  State<SearchAfter> createState() => _SearchAfterState();
}

class _SearchAfterState extends State<SearchAfter> {
  String _shown = '';

  @override
  Widget build(BuildContext context) => DebouncedQueryBuilder<String>(
    duration: const Duration(milliseconds: 300),
    onQuery: _search,
    onResult: (result) => setState(() => _shown = result),
    builder: (context, search, isLoading) =>
        _SearchField(onChanged: search, shown: _shown, isLoading: isLoading),
  );
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.onChanged,
    required this.shown,
    required this.isLoading,
  });

  final void Function(String)? onChanged;
  final String shown;
  final bool isLoading;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextField(
        onChanged: onChanged,
        decoration: const InputDecoration(labelText: 'Search'),
      ),
      const SizedBox(height: 12),
      Text(isLoading ? 'Searching...' : 'Results for "$shown"'),
    ],
  );
}
