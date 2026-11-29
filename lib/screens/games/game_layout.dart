import 'package:flutter/material.dart';

class GameLayout extends StatelessWidget {
  const GameLayout({
    super.key,
    required this.title,
    required this.rules,
    required this.status,
    required this.child,
    required this.restart,
    this.actions = const [],
  });
  final String title, rules, status;
  final Widget child;
  final VoidCallback restart;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(rules),
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    status,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: 16),
                child,
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: restart,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Нова гра'),
                    ),
                    ...actions,
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class GameGrid extends StatelessWidget {
  const GameGrid({
    super.key,
    required this.count,
    required this.columns,
    required this.label,
    required this.tap,
    this.selected,
    this.enabled,
  });
  final int count, columns;
  final String Function(int) label;
  final VoidCallback Function(int) tap;
  final bool Function(int)? selected, enabled;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final side = ((box.maxWidth - (columns - 1) * 4) / columns).clamp(
          24.0,
          100.0,
        );
        return Center(
          child: SizedBox(
            width: columns * side + (columns - 1) * 4,
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (var i = 0; i < count; i++)
                  SizedBox(
                    width: side,
                    height: side,
                    child: Semantics(
                      button: true,
                      label:
                          'Клітинка ${i + 1}: ${label(i).isEmpty ? 'порожня' : label(i)}',
                      excludeSemantics: true,
                      onTap: enabled?.call(i) == false ? null : tap(i),
                      selected: selected?.call(i),
                      child: Material(
                        color: selected?.call(i) == true
                            ? colors.primaryContainer
                            : colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          key: ValueKey('game-cell-$i'),
                          onTap: enabled?.call(i) == false ? null : tap(i),
                          borderRadius: BorderRadius.circular(6),
                          child: Center(
                            child: Text(
                              label(i),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: (side * .38 / scale).clamp(9.0, 26.0),
                                fontWeight: FontWeight.w600,
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class DirectionPad extends StatelessWidget {
  const DirectionPad({super.key, required this.move});
  final void Function(int) move;
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final entry in [
        (0, Icons.arrow_back, 'Ліворуч'),
        (1, Icons.arrow_upward, 'Вгору'),
        (3, Icons.arrow_downward, 'Вниз'),
        (2, Icons.arrow_forward, 'Праворуч'),
      ])
        IconButton.filledTonal(
          onPressed: () => move(entry.$1),
          tooltip: entry.$3,
          icon: Icon(entry.$2),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        ),
    ],
  );
}
