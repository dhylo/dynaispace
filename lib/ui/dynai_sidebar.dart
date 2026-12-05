import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../update_service.dart';
import '../version.dart';
import 'mac_tokens.dart';

const _sidebarCollapsedKey = 'sidebar.collapsed';

/// Sidebar menu item with hover state and conditional tooltip.
class _SidebarNavItem extends StatefulWidget {
  final String title;
  final IconData icon;
  final bool comingSoon;
  final bool expanded;
  final bool active;
  final VoidCallback onSelected;

  const _SidebarNavItem({
    required this.title,
    required this.icon,
    required this.comingSoon,
    required this.expanded,
    required this.active,
    required this.onSelected,
  });

  @override
  State<_SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<_SidebarNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = widget.active;
    final expanded = widget.expanded;
    final hoverBg = _hovered
        ? colors.primary.withValues(alpha: 0.10)
        : (active ? colors.primary.withValues(alpha: 0.14) : null);

    Widget child = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: () {
          if (widget.comingSoon) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(tr('${widget.title} akan segera hadir.')),
                duration: const Duration(seconds: 4),
              ),
            );
            return;
          }
          widget.onSelected();
        },
        borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
        mouseCursor: MouseCursor.defer,
        hoverColor: Colors.transparent,
        splashColor: colors.primary.withValues(alpha: 0.1),
        highlightColor: Colors.transparent,
        child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: expanded ? 10 : 0),
        decoration: BoxDecoration(
          color: hoverBg,
          borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
        ),
        child: Row(
          mainAxisAlignment: expanded
              ? MainAxisAlignment.start
              : MainAxisAlignment.center,
          children: [
            Icon(
              widget.icon,
              size: expanded ? 17 : 20,
              color: active ? colors.primary : colors.onSurfaceVariant,
            ),
            if (expanded) ...[
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  tr(widget.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active ? colors.primary : colors.onSurface,
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (widget.comingSoon)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(tr('segera'),
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
    );

    if (!expanded) {
      return Tooltip(
        message: widget.comingSoon ? '${tr(widget.title)} · coming soon' : tr(widget.title),
        child: child,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: child,
    );
  }
}

bool resolveSidebarExpanded(bool? savedCollapsed, bool compact) =>
    savedCollapsed == null ? !compact : !savedCollapsed;

/// DynaiSpace workspace sidebar.
///
/// Expanded menampilkan logo horizontal, collapsed menampilkan logo mark.
/// Menu yang belum memiliki halaman nyata ditandai "coming soon" dan tidak
/// melakukan navigasi.
class DynaiSidebar extends StatefulWidget {
  final String selected;
  final ValueChanged<String> onSelected;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final bool reducedMotion;
  final ValueChanged<bool>? onReducedMotionChanged;
  final bool initiallyCollapsed;

  const DynaiSidebar({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.themeMode,
    required this.onThemeChanged,
    this.reducedMotion = false,
    this.onReducedMotionChanged,
    this.initiallyCollapsed = false,
  });

  @override
  State<DynaiSidebar> createState() => _DynaiSidebarState();
}

class _DynaiSidebarState extends State<DynaiSidebar> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = !widget.initiallyCollapsed;
    _loadCollapsedPreference();
  }

  Future<void> _loadCollapsedPreference() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(_sidebarCollapsedKey);
    if (saved == null || !mounted) return;
    final next = resolveSidebarExpanded(saved, widget.initiallyCollapsed);
    if (next != _expanded) setState(() => _expanded = next);
  }

  Future<void> _toggleSidebar() async {
    final next = !_expanded;
    setState(() => _expanded = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_sidebarCollapsedKey, !next);
  }

  bool get _animate =>
      !widget.reducedMotion && !MediaQuery.disableAnimationsOf(context);

  Duration get _duration => _animate
      ? const Duration(milliseconds: 220)
      : Duration.zero;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: _duration,
      curve: Curves.easeOutCubic,
      width: _expanded
          ? MacMetrics.sidebarWidth
          : MacMetrics.sidebarCollapsedWidth,
      color: colors.surfaceContainerHighest,
      padding: EdgeInsets.fromLTRB(_expanded ? 12 : 6, 12, _expanded ? 12 : 6, 4),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _brandHeader(context),
            const SizedBox(height: 8),
            _newButton(context),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_expanded) _label(context, tr('Ruang Kerja')),
                    _item(context, 'Beranda', Icons.home_outlined, false),
                    _item(context, 'Projects', Icons.folder_outlined, true),
                    _item(context, 'Tasks', Icons.checklist_outlined, true),
                    _item(context, 'Documents',
                        Icons.description_outlined, true),
                    const SizedBox(height: 6),
                    if (_expanded) _label(context, tr('TAPAS HUB')),
                    _item(context, 'Inspeksi Bulanan',
                        Icons.fact_check_outlined, false),
                    _item(context, 'Evidence SLA Bulanan',
                        Icons.photo_library_outlined, false),
                    const SizedBox(height: 6),
                    if (_expanded) _label(context, tr('Kecerdasan')),
                    _item(context, 'Dynai AI', Icons.auto_awesome_outlined,
                        true),
                    const SizedBox(height: 6),
                    if (_expanded) _label(context, tr('Pengeditan')),
                    _item(context, 'CapCut PRO', Icons.movie_outlined, true),
                    const SizedBox(height: 6),
                    if (_expanded) _label(context, tr('Sistem')),
                    _item(context, 'Pengaturan Master',
                        Icons.settings_outlined, false),
                    _item(context, 'Verifikasi Dokumen',
                        Icons.verified_user_outlined, false),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Divider(
              height: 1,
              thickness: 1,
              color: colors.outlineVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 6),
            _themeSwitch(context),
            const SizedBox(height: 4),
            _motionSwitch(context),
            _updateSwitch(context),
            if (_expanded) ...[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: InkWell(
                  onTap: () => _openRepo(context),
                  borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
                  child: Text(
                    'v$appVersion · DynaiSpace',
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 10,
                      decoration: TextDecoration.underline,
                      decorationColor: colors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
    );
  }

  Widget _brandHeader(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (!_expanded) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 48,
            child: Center(
              child: Image.asset(
                'assets/images/dynaispace-app-icon.png',
                width: 40,
                height: 40,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, _, _) => Icon(
                  Icons.auto_awesome,
                  size: 34,
                  color: colors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: IconButton(
              tooltip: tr('Luas sidebar'),
              onPressed: _toggleSidebar,
              icon: const Icon(Icons.menu_open, size: 20),
              style: IconButton.styleFrom(
                backgroundColor: colors.surfaceContainerHighest,
                foregroundColor: colors.onSurfaceVariant,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.max,
      children: [
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 40),
            child: Image.asset(
              Theme.of(context).brightness == Brightness.light
                  ? 'assets/images/dynaispace-logo-horizontal-light.png'
                  : 'assets/images/dynaispace-logo-horizontal-dark.png',
              height: 40,
              fit: BoxFit.contain,
              alignment: Alignment.centerLeft,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, _, _) => Image.asset(
                'assets/images/dynaispace-app-icon.png',
                width: 40,
                height: 40,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: tr('Ciutkan sidebar'),
          onPressed: _toggleSidebar,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 24, minHeight: 28),
          icon: const Icon(Icons.menu, size: 18),
        ),
      ],
    );
  }

  Widget _newButton(BuildContext context) {
    Future<void> openMenu() async {
      final value = await showMenu<String>(
        context: context,
        position: const RelativeRect.fromLTRB(80, 110, 1000, 1000),
        items: [
          PopupMenuItem(
              value: 'New Inspection', child: Text(tr('Inspeksi baru'))),
          PopupMenuItem(value: 'New SLA', child: Text(tr('Bukti SLA baru'))),
        ],
      );
      if (value != null && context.mounted) widget.onSelected(value);
    }

    if (!_expanded) {
      final colors = Theme.of(context).colorScheme;
      return Center(
        child: SizedBox(
          width: 44,
          height: 44,
          child: IconButton(
            tooltip: tr('Buat baru'),
            onPressed: openMenu,
            icon: const Icon(Icons.add, size: 22),
            style: IconButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
              ),
            ),
          ),
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      height: 34,
      child: FilledButton.icon(
        onPressed: openMenu,
        icon: const Icon(Icons.add, size: 16),
        label: Text(tr('Baru'), style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  Widget _label(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 5),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
  Widget _item(BuildContext context, String title, IconData icon, bool comingSoon) {
    final active = title == widget.selected;
    return _SidebarNavItem(
      title: title,
      icon: icon,
      comingSoon: comingSoon,
      expanded: _expanded,
      active: active,
      onSelected: () => widget.onSelected(title),
    );
  }

  Widget _themeSwitch(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (!_expanded) {
      // Collapsed: single IconButton that cycles light → dark → system
      const modes = [ThemeMode.light, ThemeMode.dark, ThemeMode.system];
      const icons = [Icons.light_mode, Icons.dark_mode, Icons.brightness_auto];
      const tooltips = ['Tema terang', 'Tema gelap', 'Tema sistem'];
      final currentIndex = modes.indexOf(widget.themeMode);
      final nextIndex = (currentIndex + 1) % modes.length;
      return Center(
        child: SizedBox(
          width: 40,
          height: 40,
          child: IconButton(
            tooltip: tr(tooltips[nextIndex]),
            onPressed: () => widget.onThemeChanged(modes[nextIndex]),
            icon: Icon(
              icons[currentIndex],
              size: 20,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    // Expanded: show 3 segments with labels
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(
              tr('Tampilan'),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Container(
            height: 28,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Row(
              children: [
                _themeSegment(context, Icons.light_mode, ThemeMode.light, 'Tema terang'),
                _divider(context),
                _themeSegment(context, Icons.dark_mode, ThemeMode.dark, 'Tema gelap'),
                _divider(context),
                _themeSegment(context, Icons.brightness_auto, ThemeMode.system, 'Tema sistem'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(BuildContext context) => Container(
        width: 1,
        height: 20,
        color: Theme.of(context).colorScheme.outlineVariant,
      );

  Widget _themeSegment(BuildContext context, IconData icon, ThemeMode value, String tooltip) {
    final colors = Theme.of(context).colorScheme;
    final active = widget.themeMode == value;
    return Expanded(
      child: Tooltip(
        message: tr(tooltip),
        child: InkWell(
          onTap: () => widget.onThemeChanged(value),
          borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
          child: Container(
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? colors.primary.withValues(alpha: 0.14) : null,
              borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
            ),
            child: Icon(
              icon,
              size: 15,
              color: active ? colors.primary : colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _motionSwitch(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (!_expanded) {
      return Center(
        child: SizedBox(
          width: 40,
          height: 40,
          child: IconButton(
            tooltip: tr('Gerakan Minimal'),
            onPressed: () =>
                widget.onReducedMotionChanged?.call(!widget.reducedMotion),
            icon: Icon(
              widget.reducedMotion
                  ? Icons.motion_photos_off_outlined
                  : Icons.animation_outlined,
              size: 20,
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      child: InkWell(
        onTap: () => widget.onReducedMotionChanged?.call(!widget.reducedMotion),
        borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Row(
            children: [
              Icon(
                widget.reducedMotion
                    ? Icons.motion_photos_off_outlined
                    : Icons.animation_outlined,
                size: 14,
                color: colors.onSurfaceVariant,
              ),
              if (_expanded) ...[
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    tr('Gerakan Minimal'),
                    style: TextStyle(fontSize: 11, color: colors.onSurface),
                  ),
                ),
                SizedBox(
                  width: 34,
                  height: 22,
                  child: Transform.scale(
                    scale: 0.55,
                    child: Switch(
                      value: widget.reducedMotion,
                      onChanged: widget.onReducedMotionChanged,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _updateSwitch(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (!_expanded) {
      return Center(
        child: SizedBox(
          width: 40,
          height: 40,
          child: IconButton(
            tooltip: tr('Cek Update'),
            onPressed: () => checkForUpdate(context, force: true),
            icon: const Icon(Icons.system_update, size: 20),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      child: InkWell(
        onTap: () => checkForUpdate(context, force: true),
        borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(MacMetrics.smallRadius),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Row(
            children: [
              Icon(
                Icons.system_update,
                size: 14,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  tr('Cek Update'),
                  style: TextStyle(fontSize: 11, color: colors.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openRepo(BuildContext context) async {
    final uri = Uri.parse('https://github.com/dhylo/dynaispace-release');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
