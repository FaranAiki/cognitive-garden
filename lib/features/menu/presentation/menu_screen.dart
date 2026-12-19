import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openGame(GameDef game) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => game.builder()));
  }

  void _showScoreboard(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primaryColor = theme.colorScheme.primary;

    showDialog(
      context: context,
      builder: (context) {
        final scores = HighScoreService.instance.getAllScores();
        final trackedGames = kGameRegistry.where((g) => g.scoreId != null).toList();

        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: 500,
              maxHeight: MediaQuery.of(context).size.height * 0.75,
            ),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: primaryColor.withOpacity(0.2), width: 1.5),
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
                  child: scores.isEmpty
                      ? Center(
                          child: Text(
                            l10n.noScoresYet,
                            style: theme.textTheme.bodyLarge?.copyWith(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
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

    return Scaffold(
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
          Container(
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
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ScrollConfiguration(
                  behavior: NoScrollbarScrollBehavior(),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24),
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
                        const SizedBox(height: 24),

                        // Category selector
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          decoration: BoxDecoration(
                            color: isLight ? Colors.white.withOpacity(0.9) : const Color(0xFF1E293B).withOpacity(0.6),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: primaryColor.withOpacity(0.4), width: 1.5),
                            boxShadow: [BoxShadow(color: primaryColor.withOpacity(0.08), blurRadius: 10, offset: const Offset(0, 4))],
                          ),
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

                        // Search
                        Container(
                          margin: const EdgeInsets.only(bottom: 24),
                          decoration: BoxDecoration(
                            color: isLight ? Colors.white.withOpacity(0.9) : const Color(0xFF1E293B).withOpacity(0.6),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: primaryColor.withOpacity(0.4), width: 1.5),
                          ),
                          child: TextField(
                            controller: _searchController,
                            style: TextStyle(color: isLight ? Colors.black : Colors.white),
                            decoration: InputDecoration(
                              hintText: l10n.search,
                              prefixIcon: Icon(Icons.search, color: primaryColor),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            ),
                            onChanged: (val) => setState(() => searchQuery = val.toLowerCase()),
                          ),
                        ),

                        ..._buildGameSections(l10n),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildGameSections(AppLocalizations l10n) {
    final categories = selectedCategory == null ? GameCategory.values : <GameCategory>[selectedCategory!];
    final widgets = <Widget>[];
    for (final cat in categories) {
      final games = kGameRegistry.where((g) {
        if (g.category != cat) return false;
        if (searchQuery.isEmpty) return true;
        final title = g.title(l10n).toLowerCase();
        final sub = g.subtitle(l10n).toLowerCase();
        return title.contains(searchQuery) || sub.contains(searchQuery);
      }).toList();
      if (games.isEmpty) continue;
      widgets.add(_CategorySection(
        title: cat.label(l10n),
        children: games
            .map((g) => _MenuButton(
                  title: g.title(l10n),
                  subtitle: g.subtitle(l10n),
                  icon: g.icon,
                  gradient: g.gradient,
                  onTap: () => _openGame(g),
                ))
            .toList(),
      ));
    }
    return widgets;
  }

  void _showLanguageSelector(BuildContext context, WidgetRef ref) {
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

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: primaryColor.withOpacity(0.2), width: 1.5),
          ),
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.selectLanguage, style: theme.textTheme.titleLarge),
              const SizedBox(height: 20),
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
      ),
    );
  }

  void _showAdvancedSettings(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    showDialog(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, child) {
          final currentSettings = ref.watch(settingsProvider);
          final isLight = currentSettings.themeMode == ThemeMode.light;

          return Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: primaryColor.withOpacity(0.2), width: 1.5),
              ),
              padding: const EdgeInsets.all(24.0),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.advancedSettings, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 24),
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
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _CategorySection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12, top: 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: isLight
                      ? const Color(0xFF0284C7).withOpacity(0.8)
                      : const Color(0xFF38BDF8).withOpacity(0.7),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
          ),
        ),
        ...children.expand((w) => [w, const SizedBox(height: 12)]),
        const SizedBox(height: 12),
      ],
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
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: isSelected ? themeColor : (isLight ? Colors.black87 : Colors.white70),
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
      ),
      trailing: isSelected ? Icon(Icons.check_circle, color: themeColor) : null,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedScale(
        scale: _isHovered ? 1.02 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: widget.gradient[0].withOpacity(isLight ? 0.08 : 0.15),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Material(
              color: isLight ? Colors.white.withOpacity(0.9) : const Color(0xFF1E293B).withOpacity(0.6),
              child: InkWell(
                onTap: widget.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: widget.gradient,
                          ),
                          borderRadius: BorderRadius.circular(12),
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
                      Icon(Icons.chevron_right, color: isLight ? Colors.black26 : Colors.white.withOpacity(0.2), size: 20),
                    ],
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

class _CircleIconButton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), shape: BoxShape.circle),
      child: IconButton(icon: Icon(icon, color: color), tooltip: tooltip, onPressed: onPressed),
    );
  }
}

class NoScrollbarScrollBehavior extends ScrollBehavior {
  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }
}
