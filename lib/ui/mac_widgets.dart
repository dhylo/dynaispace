import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import 'mac_tokens.dart';
import 'dynai_sidebar.dart';

class MacThemeScope extends InheritedWidget {
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;
  final bool reducedMotion;
  final ValueChanged<bool> onReducedMotionChanged;

  const MacThemeScope({
    super.key,
    required this.mode,
    required this.onChanged,
    required this.reducedMotion,
    required this.onReducedMotionChanged,
    required super.child,
  });

  static MacThemeScope of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MacThemeScope>()!;
  }

  @override
  bool updateShouldNotify(MacThemeScope oldWidget) =>
      mode != oldWidget.mode || reducedMotion != oldWidget.reducedMotion;
}

class MacCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  const MacCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: margin,
      child: Padding(padding: padding, child: child),
    );
  }
}

class MacSection extends StatelessWidget {
  final String title;
  final Widget child;

  const MacSection({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),
        MacCard(padding: EdgeInsets.zero, child: child),
      ],
    );
  }
}

class MacToolbar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? leading;

  const MacToolbar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.leading,
  });

  @override
  Size get preferredSize => const Size.fromHeight(MacMetrics.toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      child: Container(
        height: MacMetrics.toolbarHeight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        ),
        child: Row(
          children: [
            if (leading != null)
              leading!
            else if (Navigator.canPop(context))
              IconButton(
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                tooltip: tr('Kembali'),
                style: IconButton.styleFrom(
                  backgroundColor: colors.surfaceContainerHighest,
                  foregroundColor: colors.onSurface,
                  shape: const CircleBorder(),
                ),
              ),
            if (leading != null || Navigator.canPop(context))
              const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).appBarTheme.titleTextStyle,
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ),
const SizedBox(width: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: actions,
            ),
          ],
        ),
      ),
    );
  }
}

class MacScaffold extends StatelessWidget {
  final String selected;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget body;
  final Widget? floatingActionButton;
  final ValueChanged<String>? onSelected;
  final bool showSidebar;

  const MacScaffold({
    super.key,
    required this.selected,
    required this.title,
    required this.body,
    this.subtitle,
    this.actions = const [],
    this.floatingActionButton,
    this.onSelected,
    this.showSidebar = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: floatingActionButton,
      body: MacShell(
        selected: selected,
        title: title,
        subtitle: subtitle,
        actions: actions,
        onSelected: onSelected,
        showSidebar: showSidebar,
        child: body,
      ),
    );
  }
}

class MacShell extends StatelessWidget {
  final String selected;
  final Widget child;
  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final ValueChanged<String>? onSelected;
  final bool showSidebar;

  const MacShell({
    super.key,
    required this.selected,
    required this.child,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.onSelected,
    this.showSidebar = true,
  });

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          final nav = Navigator.of(context);
          if (nav.canPop()) nav.maybePop();
        },
      },
      child: Focus(autofocus: true, child: _buildBody(context)),
    );
  }

  Widget _buildBody(BuildContext context) {
    final themeScope = MacThemeScope.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showSidebar)
              DynaiSidebar(
                selected: selected,
                initiallyCollapsed: compact,
                themeMode: themeScope.mode,
                onThemeChanged: themeScope.onChanged,
                reducedMotion: themeScope.reducedMotion,
                onReducedMotionChanged: themeScope.onReducedMotionChanged,
                onSelected: (value) {
                  if (value == selected && value != 'New Inspection' &&
                      value != 'New SLA') {
                    return;
                  }
                  if (onSelected != null) {
                    onSelected!(value);
                    return;
                  }
                  if (value == 'Beranda') {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                },
              ),
            Expanded(
              child: Column(
                children: [
                  if (title != null)
                    MacToolbar(
                        title: title!, subtitle: subtitle, actions: actions),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
