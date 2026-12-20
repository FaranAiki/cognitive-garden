import 'dart:async';

import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/game_registry.dart';
import '../../../core/high_score_service.dart';
import '../../../core/locale_provider.dart';
import '../../../core/settings_provider.dart';

class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  GameCategory? selectedCategory; // null = All
  String searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _openGame(GameDef game) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (context, animation, secondaryAnimation) => game.builder(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _showScoreboard(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primaryColor = theme.colorScheme.primary;
    final scoresFuture = HighScoreService.instance.init().then((_) => HighScoreService.instance.getAllScores());
    final trackedGames = kGameRegistry.where((g) => g.scoreId != null).toList(growable: false);

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: l10n.scoreboard,
      barrierColor: Colors.black.withOpacity(0.35),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: 500,
                maxHeight: MediaQuery.of(context).size.height * 0.75,
              ),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: primaryColor.withOpacity(0.2), width: 1.5),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.18), blurRadius: 32, offset: const Offset(0, 12)),
                ],
              ),
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.emoji_events_outlined, color: Colors.amber, size: 28),
                      const SizedBox(width: 8),
                      Text(
                        l10n.scoreboard,
                        style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: FutureBuilder<Map<String, int>>(
                      future: scoresFuture,
                      builder: (context, snapshot) {
                        final scores = snapshot.data;
                        if (scores == null) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (scores.isEmpty) {
                          return Center(
                            child: Text(
                              l10n.noScoresYet,
                              style: theme.textTheme.bodyLarge?.copyWith(color: Colors.grey),
                            ),
                          );
                        }
                        return ListView.builder(
                          itemCount: trackedGames.length,
                          itemBuilder: (context, index) {
                            final game = trackedGames[index];
                            final highScore = scores[game.scoreId] ?? 0;
                            final gameColor = game.gradient.first;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: isLight
                                    ? Colors.black.withOpacity(0.02)
                                    : const Color(0xFF1E293B).withOpacity(0.4),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: isLight ? Colors.black12 : Colors.white10),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: gameColor.withOpacity(0.15),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(game.icon, color: gameColor, size: 24),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Text(
                                      game.title(l10n),
                                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Icon(Icons.emoji_events, color: Colors.amber.shade600, size: 20),
                                      const SizedBox(width: 6),
                                      Text(
                                        '$highScore',
                                        style: theme.textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w900,
                                          color: primaryColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 0,
                      ),
                      child: Text(l10n.ok, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primaryColor = theme.colorScheme.primary;

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): const ActivateIntent(),
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): const ActivateIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            _scrollController.animateTo(
              0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
            );
            _searchFocusNode.requestFocus();
            _searchController.selection = TextSelection(baseOffset: 0, extentOffset: _searchController.text.length);
            return null;
          }),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          _CircleIconButton(
            icon: Icons.emoji_events,
            color: Colors.amber,
            tooltip: l10n.scoreboard,
            onPressed: () => _showScoreboard(context),
            margin: const EdgeInsets.only(right: 8),
          ),
          _CircleIconButton(
            icon: Icons.settings,
            color: const Color(0xFF38BDF8),
            onPressed: () => _showAdvancedSettings(context, ref),
            margin: const EdgeInsets.only(right: 8),
          ),
          _CircleIconButton(
            icon: Icons.language,
            color: const Color(0xFF38BDF8),
            onPressed: () => _showLanguageSelector(context, ref),
            margin: const EdgeInsets.only(right: 16),
          ),
        ],
      ),
      body: Stack(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.5, -0.6),
                radius: 1.5,
                colors: isLight
                    ? [const Color(0xFFF8FAFC), const Color(0xFFE2E8F0)]
                    : [const Color(0xFF0F172A), const Color(0xFF030712)],
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                  child: Column(
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.0, end: 1.0),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, child) => Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(0, (1 - value) * 14),
                            child: child,
                          ),
                        ),
                        child: Column(
                          children: [
                            ShaderMask(
                              shaderCallback: (bounds) => const LinearGradient(
                                colors: [Color(0xFF38BDF8), Color(0xFF818CF8)],
                              ).createShader(bounds),
                              child: Text(
                                l10n.miniGamesHub,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.displaySmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(height: 2, width: 60, color: const Color(0xFF38BDF8).withOpacity(0.3)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Category selector (pinned)
                      _FilterCard(
                        isLight: isLight,
                        primaryColor: primaryColor,
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<GameCategory?>(
                            value: selectedCategory,
                            isExpanded: true,
                            dropdownColor: isLight ? Colors.white : const Color(0xFF0F172A),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: isLight ? const Color(0xFF0F172A) : Colors.white,
                            ),
                            icon: Icon(Icons.arrow_drop_down, color: primaryColor, size: 28),
                            items: [
                              DropdownMenuItem<GameCategory?>(value: null, child: Text(l10n.all)),
                              ...GameCategory.values.map(
                                (c) => DropdownMenuItem<GameCategory?>(value: c, child: Text(c.label(l10n))),
                              ),
                            ],
                            onChanged: (val) => setState(() => selectedCategory = val),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Search (pinned)
                      _FilterCard(
                        isLight: isLight,
                        primaryColor: primaryColor,
                        padding: EdgeInsets.zero,
                        margin: const EdgeInsets.only(bottom: 12),
                        child: TextField(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          style: TextStyle(color: isLight ? Colors.black : Colors.white),
                          decoration: InputDecoration(
                            hintText: l10n.search,
                            prefixIcon: Icon(Icons.search, color: primaryColor),
                            suffixIcon: searchQuery.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    color: isLight ? Colors.black45 : Colors.white54,
                                    onPressed: () {
                                      _searchDebounce?.cancel();
                                      _searchController.clear();
                                      setState(() => searchQuery = '');
                                    },
                                  ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          ),
                          onChanged: (val) {
                            _searchDebounce?.cancel();
                            _searchDebounce = Timer(const Duration(milliseconds: 180), () {
                              if (!mounted) return;
                              final next = val.toLowerCase();
                              if (next == searchQuery) return;
                              setState(() => searchQuery = next);
                            });
                          },
                        ),
                      ),

                      Expanded(
                        child: ScrollConfiguration(
                          behavior: const NoScrollbarScrollBehavior(),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            child: KeyedSubtree(
                              key: ValueKey<String>(selectedCategory?.name ?? 'all'),
                              child: _MenuGameList(
                                controller: _scrollController,
                                entries: _buildEntries(l10n),
                                emptyLabel: l10n.noScoresYet,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
          ),
        ),
      ),
    );
  }

  List<_MenuEntry> _buildEntries(AppLocalizations l10n) {
    final categories = selectedCategory == null ? GameCategory.values : <GameCategory>[selectedCategory!];
    final entries = <_MenuEntry>[];
    int visibleIndex = 0;
    for (final cat in categories) {
      final sectionStart = entries.length;
      for (final g in kGameRegistry) {
        if (g.category != cat) continue;
        if (searchQuery.isNotEmpty) {
          final q = searchQuery;
          final title = g.title(l10n).toLowerCase();
          if (!title.contains(q)) {
            final sub = g.subtitle(l10n).toLowerCase();
            if (!sub.contains(q)) continue;
          }
        }
        if (entries.length == sectionStart) {
          entries.add(_MenuEntry.header(cat.label(l10n)));
        }
        entries.add(_MenuEntry.game(g, visibleIndex));
        visibleIndex++;
      }
      if (entries.length > sectionStart) {
        entries.add(const _MenuEntry.spacer());
      }
    }
    return entries;
  }

  Future<void> _showLanguageSelector(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final locales = const [
      ('English', 'en'),
      ('Indonesia', 'id'),
      ('Mandarin', 'zh'),
      ('Japanese', 'ja'),
      ('Русский', 'ru'),
      ('Español', 'es'),
      ('العربية', 'ar'),
      ('हिन्दी', 'hi'),
      ('Français', 'fr'),
    ];

    await _showAnimatedDialog<void>(
      context: context,
      builder: (context) => _DialogShell(
        title: l10n.selectLanguage,
        primaryColor: primaryColor,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...locales.map((e) => _LangTile(
                  label: e.$1,
                  isSelected: ref.read(localeProvider).languageCode == e.$2,
                  onTap: () {
                    ref.read(localeProvider.notifier).state = Locale(e.$2);
                    Navigator.pop(context);
                  },
                )),
          ],
        ),
      ),
    );
  }

  Future<void> _showAdvancedSettings(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    await _showAnimatedDialog<void>(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, child) {
          final currentSettings = ref.watch(settingsProvider);
          final isLight = currentSettings.themeMode == ThemeMode.light;

          return _DialogShell(
            title: l10n.advancedSettings,
            primaryColor: primaryColor,
            scrollable: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(l10n.themeMode, style: theme.textTheme.bodyMedium),
                    Row(
                      children: [
                        ChoiceChip(
                          label: Text(l10n.dark),
                          selected: !isLight,
                          onSelected: (selected) {
                            if (selected) ref.read(settingsProvider.notifier).setThemeMode(ThemeMode.dark);
                          },
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(l10n.light),
                          selected: isLight,
                          onSelected: (selected) {
                            if (selected) ref.read(settingsProvider.notifier).setThemeMode(ThemeMode.light);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(l10n.fontStyle, style: theme.textTheme.bodyMedium),
                    DropdownButton<String>(
                      value: currentSettings.fontFamily,
                      dropdownColor: theme.colorScheme.surface,
                      style: theme.textTheme.bodyMedium,
                      items: const [
                        DropdownMenuItem(value: 'Inter', child: Text('Inter')),
                        DropdownMenuItem(value: 'Roboto', child: Text('Roboto')),
                        DropdownMenuItem(value: 'Poppins', child: Text('Poppins')),
                        DropdownMenuItem(value: 'Orbitron', child: Text('Orbitron')),
                        DropdownMenuItem(value: 'Lato', child: Text('Lato')),
                      ],
                      onChanged: (val) {
                        if (val != null) ref.read(settingsProvider.notifier).setFontFamily(val);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.fontSize((currentSettings.fontSizeMultiplier * 100).toInt().toString()),
                      style: theme.textTheme.bodyMedium,
                    ),
                    Slider(
                      value: currentSettings.fontSizeMultiplier,
                      min: 0.8,
                      max: 1.4,
                      divisions: 6,
                      activeColor: theme.colorScheme.primary,
                      onChanged: (val) => ref.read(settingsProvider.notifier).setFontSize(val),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
  }
}

Future<T?> _showAnimatedDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withOpacity(0.35),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _DialogShell extends StatelessWidget {
  final String title;
  final Color primaryColor;
  final Widget child;
  final bool scrollable;
  const _DialogShell({
    required this.title,
    required this.primaryColor,
    required this.child,
    this.scrollable = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: theme.textTheme.titleLarge),
        const SizedBox(height: 20),
        child,
      ],
    );
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 520),
          margin: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: primaryColor.withOpacity(0.2), width: 1.5),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.18), blurRadius: 32, offset: const Offset(0, 12))],
          ),
          padding: const EdgeInsets.all(24.0),
          child: scrollable ? SingleChildScrollView(child: content) : content,
        ),
      ),
    );
  }
}

class _FilterCard extends StatelessWidget {
  final Widget child;
  final bool isLight;
  final Color primaryColor;
  final EdgeInsets padding;
  final EdgeInsets margin;
  const _FilterCard({
    required this.child,
    required this.isLight,
    required this.primaryColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: isLight ? Colors.white.withOpacity(0.9) : const Color(0xFF1E293B).withOpacity(0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primaryColor.withOpacity(0.4), width: 1.5),
        boxShadow: [BoxShadow(color: primaryColor.withOpacity(0.08), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: child,
    );
  }
}

class _StaggerIn extends StatelessWidget {
  final int index;
  final Widget child;
  const _StaggerIn({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    // Cap stagger to avoid long/expensive animations on large lists.
    if (index > 10) return child;
    final ms = 220 + (index * 28);
    return TweenAnimationBuilder<double>(
      key: ValueKey('stagger-$index-${child.hashCode}'),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(offset: Offset(0, (1 - value) * 8), child: child),
      ),
      child: child,
    );
  }
}

class _LangTile extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  const _LangTile({required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? const Color(0xFF0284C7) : const Color(0xFF38BDF8);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 32),
      title: AnimatedDefaultTextStyle(
        duration: const Duration(milliseconds: 180),
        style: (Theme.of(context).textTheme.bodyLarge ?? const TextStyle()).copyWith(
          color: isSelected ? themeColor : (isLight ? Colors.black87 : Colors.white70),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        child: Text(label),
      ),
      trailing: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: isSelected
            ? Icon(Icons.check_circle, key: const ValueKey('on'), color: themeColor)
            : const SizedBox(key: ValueKey('off'), width: 24),
      ),
      onTap: onTap,
    );
  }
}

class _MenuButton extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> gradient;
  final VoidCallback onTap;

  const _MenuButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  @override
  State<_MenuButton> createState() => _MenuButtonState();
}

class _MenuButtonState extends State<_MenuButton> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final active = _isHovered || _isPressed;
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapCancel: () => setState(() => _isPressed = false),
        onTapUp: (_) => setState(() => _isPressed = false),
        child: AnimatedScale(
          scale: _isPressed ? 0.985 : (_isHovered ? 1.015 : 1.0),
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: widget.gradient[0].withOpacity(active ? (isLight ? 0.14 : 0.22) : (isLight ? 0.06 : 0.12)),
                  blurRadius: active ? 14 : 8,
                  offset: Offset(0, active ? 6 : 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Material(
                color: isLight ? Colors.white.withOpacity(0.92) : const Color(0xFF1E293B).withOpacity(0.62),
                child: InkWell(
                  onTap: widget.onTap,
                  splashColor: widget.gradient[0].withOpacity(0.10),
                  highlightColor: widget.gradient[0].withOpacity(0.06),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: widget.gradient,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: widget.gradient[0].withOpacity(active ? 0.45 : 0.2),
                                blurRadius: active ? 14 : 6,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(widget.icon, color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: isLight ? const Color(0xFF0F172A) : Colors.white,
                                    ),
                              ),
                              Text(
                                widget.subtitle,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                      color: isLight ? const Color(0xFF475569) : Colors.white.withOpacity(0.5),
                                    ),
                              ),
                            ],
                          ),
                        ),
                        AnimatedSlide(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          offset: Offset(active ? 0.12 : 0, 0),
                          child: Icon(
                            Icons.chevron_right,
                            color: isLight ? Colors.black26 : Colors.white.withOpacity(0.25),
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatefulWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;
  final String? tooltip;
  final EdgeInsets margin;
  const _CircleIconButton({
    required this.icon,
    required this.color,
    required this.onPressed,
    this.tooltip,
    this.margin = EdgeInsets.zero,
  });

  @override
  State<_CircleIconButton> createState() => _CircleIconButtonState();
}

class _CircleIconButtonState extends State<_CircleIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final button = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      margin: widget.margin,
      decoration: BoxDecoration(
        color: _hovered ? widget.color.withOpacity(0.14) : Colors.white.withOpacity(0.05),
        shape: BoxShape.circle,
      ),
      child: IconButton(icon: Icon(widget.icon, color: widget.color), onPressed: widget.onPressed),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: widget.tooltip == null ? button : Tooltip(message: widget.tooltip!, child: button),
    );
  }
}

class NoScrollbarScrollBehavior extends ScrollBehavior {
  const NoScrollbarScrollBehavior();
  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }
}

class _MenuEntry {
  final String? title;
  final GameDef? game;
  final int? index;
  final bool isSpacer;
  const _MenuEntry._({this.title, this.game, this.index, this.isSpacer = false});
  const _MenuEntry.header(String this.title) : game = null, index = null, isSpacer = false;
  const _MenuEntry.game(GameDef this.game, int this.index) : title = null, isSpacer = false;
  const _MenuEntry.spacer() : title = null, game = null, index = null, isSpacer = true;
}

class _MenuGameList extends StatelessWidget {
  final ScrollController controller;
  final List<_MenuEntry> entries;
  final String emptyLabel;
  const _MenuGameList({required this.controller, required this.entries, required this.emptyLabel});

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return ListView(
        controller: controller,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 32),
            child: Center(
              child: Text(emptyLabel, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey)),
            ),
          ),
        ],
      );
    }
    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        if (e.isSpacer) return const SizedBox(height: 12);
        if (e.title != null) return _CategoryHeader(title: e.title!);
        final g = e.game!;
        final l10n = AppLocalizations.of(context)!;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _StaggerIn(
            index: e.index!,
            child: RepaintBoundary(
              child: _MenuButton(
                title: g.title(l10n),
                subtitle: g.subtitle(l10n),
                icon: g.icon,
                gradient: g.gradient,
                onTap: () => _openMenuGame(context, g),
              ),
            ),
          ),
        );
      },
    );
  }
}

void _openMenuGame(BuildContext context, GameDef game) {
  final state = context.findAncestorStateOfType<_MenuScreenState>();
  state?._openGame(game);
}

class _CategoryHeader extends StatelessWidget {
  final String title;
  const _CategoryHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12, top: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: isLight ? const Color(0xFF0284C7).withOpacity(0.8) : const Color(0xFF38BDF8).withOpacity(0.7),
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
      ),
    );
  }
}
