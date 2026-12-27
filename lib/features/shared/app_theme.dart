import 'package:flutter/material.dart';

import 'app_appearance.dart';

// Match the bottom-navigation layout, including narrow desktop windows.
bool usesMobileLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 840;

/// Reveal the shortcut only when scrolling back toward the filters.
class ScrollToTop extends StatefulWidget {
  final Widget child;
  const ScrollToTop({super.key, required this.child});

  @override
  State<ScrollToTop> createState() => _ScrollToTopState();
}

class _ScrollToTopState extends State<ScrollToTop> {
  ScrollableState? target;

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final metrics = notification.metrics;
    final delta = notification is ScrollUpdateNotification
        ? notification.scrollDelta
        : null;
    if (metrics.pixels <= metrics.viewportDimension || (delta ?? 0) > 0) {
      if (target != null) setState(() => target = null);
    } else if (delta != null && delta < 0 && target == null) {
      final scrollable = notification.context
          ?.findAncestorStateOfType<ScrollableState>();
      if (scrollable != null) setState(() => target = scrollable);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!usesMobileLayout(context)) return widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: widget.child,
        ),
        if (target?.mounted == true)
          Positioned(
            right: 12,
            bottom: 16,
            child: FloatingActionButton.small(
              heroTag: null,
              tooltip: '回到顶部',
              onPressed: () {
                final state = target;
                setState(() => target = null);
                if (state == null || !state.mounted) return;
                if (MediaQuery.disableAnimationsOf(context)) {
                  state.position.jumpTo(0);
                } else {
                  state.position.animateTo(
                    0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  );
                }
              },
              child: const Icon(Icons.arrow_upward_rounded),
            ),
          ),
      ],
    );
  }
}

class MobileHeading extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget action;
  const MobileHeading({
    super.key,
    required this.title,
    this.subtitle,
    required this.action,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: LayoutBuilder(
      builder: (context, size) {
        final text = Theme.of(context).textTheme;
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: text.titleLarge),
            if (subtitle != null) Text(subtitle!, style: text.bodySmall),
          ],
        );
        if (size.maxWidth < MediaQuery.textScalerOf(context).scale(300)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [heading, action],
          );
        }
        return Row(
          children: [
            Expanded(child: heading),
            const SizedBox(width: 6),
            action,
          ],
        );
      },
    ),
  );
}

ThemeData animeLogTheme({
  Brightness brightness = Brightness.light,
  AppAccent accent = AppAccent.teal,
}) {
  final dark = brightness == Brightness.dark;
  final seeded = ColorScheme.fromSeed(
    seedColor: accent.seed,
    brightness: brightness,
  );
  final teal = accent == AppAccent.teal;
  final colors = seeded.copyWith(
    primary: teal
        ? (dark ? const Color(0xff7de1c8) : accent.seed)
        : seeded.primary,
    onPrimary: teal
        ? (dark ? const Color(0xff07382d) : Colors.white)
        : seeded.onPrimary,
    primaryContainer: !teal
        ? seeded.primaryContainer
        : dark
        ? const Color(0xff183c34)
        : const Color(0xffe2f3ed),
    onPrimaryContainer: !teal
        ? seeded.onPrimaryContainer
        : dark
        ? const Color(0xffa2e6cf)
        : const Color(0xff145345),
    surfaceTint: Colors.transparent,
    surface: dark ? const Color(0xff1b1d22) : Colors.white,
    onSurface: dark ? const Color(0xfff1f2f6) : const Color(0xff1c2029),
    onSurfaceVariant: dark ? const Color(0xffadb2bf) : const Color(0xff606777),
    surfaceContainerLowest: dark ? const Color(0xff101115) : Colors.white,
    surfaceContainerLow: dark
        ? const Color(0xff212329)
        : const Color(0xffeff1f5),
    surfaceContainer: dark ? const Color(0xff272a31) : const Color(0xffe9ecf2),
    surfaceContainerHigh: dark
        ? const Color(0xff30333b)
        : const Color(0xffe3e7ee),
    surfaceContainerHighest: dark
        ? const Color(0xff393e48)
        : const Color(0xffdbe0e9),
    outline: dark ? const Color(0xff858c9c) : const Color(0xff858d9d),
    outlineVariant: dark ? const Color(0xff333640) : const Color(0xffdfe3eb),
  );
  final background = dark ? const Color(0xff121317) : const Color(0xfff7f8fb);
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(11),
    borderSide: BorderSide.none,
  );
  final cursor = WidgetStateProperty.resolveWith<MouseCursor>(
    (states) => states.contains(WidgetState.disabled)
        ? SystemMouseCursors.basic
        : SystemMouseCursors.click,
  );
  ButtonStyle feedback(Color foreground) => ButtonStyle(
    mouseCursor: cursor,
    minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
    animationDuration: const Duration(milliseconds: 160),
    overlayColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.pressed)) {
        return foreground.withValues(alpha: .14);
      }
      if (states.contains(WidgetState.focused)) {
        return foreground.withValues(alpha: .14);
      }
      if (states.contains(WidgetState.hovered)) {
        return foreground.withValues(alpha: .08);
      }
      return null;
    }),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colors,
    scaffoldBackgroundColor: background,
    hoverColor: colors.primary.withValues(alpha: .07),
    focusColor: colors.primary.withValues(alpha: .14),
    highlightColor: colors.primary.withValues(alpha: .06),
    splashColor: colors.primary.withValues(alpha: .12),
    fontFamily: 'Microsoft YaHei',
    fontFamilyFallback: const ['Noto Sans CJK SC', 'sans-serif'],
    textTheme: TextTheme(
      headlineMedium: TextStyle(
        fontSize: 28,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        height: 1.5,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        height: 1.5,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      bodyLarge: TextStyle(fontSize: 15, height: 1.6, color: colors.onSurface),
      bodyMedium: TextStyle(fontSize: 14, height: 1.6, color: colors.onSurface),
      bodySmall: TextStyle(
        fontSize: 12,
        height: 1.5,
        color: colors.onSurfaceVariant,
      ),
      labelLarge: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: colors.onSurfaceVariant,
      ),
      labelSmall: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
    ),
    iconTheme: IconThemeData(color: colors.onSurfaceVariant, size: 22),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: colors.onSurface,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        color: colors.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(
          color: colors.primary.withValues(alpha: .7),
          width: 1.5,
        ),
      ),
      prefixIconColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? colors.primary
            : colors.onSurfaceVariant,
      ),
      errorBorder: border.copyWith(borderSide: BorderSide(color: colors.error)),
      focusedErrorBorder: border.copyWith(
        borderSide: BorderSide(color: colors.error, width: 2),
      ),
      disabledBorder: border,
      hoverColor: colors.primary.withValues(alpha: .035),
      alignLabelWithHint: true,
      labelStyle: TextStyle(color: colors.onSurfaceVariant, fontSize: 14),
      floatingLabelStyle: TextStyle(
        color: colors.primary,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
      helperMaxLines: 3,
      errorMaxLines: 3,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        iconSize: 18,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ).merge(feedback(colors.onPrimary)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        side: BorderSide.none,
        backgroundColor: colors.surfaceContainerLow,
        foregroundColor: colors.onSurface,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ).merge(feedback(colors.primary)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ).merge(feedback(colors.primary)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        hoverColor: colors.primary.withValues(alpha: .13),
        focusColor: colors.primary.withValues(alpha: .18),
        highlightColor: colors.primary.withValues(alpha: .22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ).merge(feedback(colors.primary)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colors.surfaceContainerLow,
      selectedColor: colors.primaryContainer,
      side: WidgetStateBorderSide.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: colors.primary, width: 1.5);
        }
        return BorderSide.none;
      }),
      labelStyle: TextStyle(
        fontSize: 13,
        color: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.onSurface.withValues(alpha: .38);
          }
          if (states.contains(WidgetState.selected)) {
            return colors.onPrimaryContainer;
          }
          return colors.onSurfaceVariant;
        }),
        fontWeight: FontWeight.w500,
      ),
      secondaryLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: colors.surface,
      indicatorColor: colors.primaryContainer,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.onSurfaceVariant,
        ),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.primary,
      linearTrackColor: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: colors.onSurfaceVariant,
      mouseCursor: cursor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    checkboxTheme: CheckboxThemeData(
      mouseCursor: cursor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    switchTheme: SwitchThemeData(mouseCursor: cursor),
    expansionTileTheme: ExpansionTileThemeData(
      shape: const Border(),
      collapsedShape: const Border(),
      iconColor: colors.primary,
      tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    popupMenuTheme: PopupMenuThemeData(
      mouseCursor: cursor,
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    tooltipTheme: const TooltipThemeData(
      waitDuration: Duration(milliseconds: 400),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.surfaceContainerHigh,
      contentTextStyle: TextStyle(
        color: colors.onSurface,
        fontSize: 13,
        height: 1.5,
      ),
      actionTextColor: colors.primary,
      disabledActionTextColor: colors.onSurfaceVariant,
      elevation: 3,
      insetPadding: const EdgeInsets.only(bottom: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant),
  );
}

ButtonStyle destructiveActionStyle(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: colors.error,
    foregroundColor: colors.onError,
  );
}

/// Compact, responsive feedback shared by every page. Keep the native snackbar
/// lifecycle, accessibility announcements and action handling.
SnackBar appSnackBar(
  BuildContext context, {
  required Widget content,
  SnackBarAction? action,
  Duration? duration,
  bool error = false,
}) {
  final media = MediaQuery.of(context);
  final colors = Theme.of(context).colorScheme;
  final availableWidth = media.size.width - media.padding.horizontal - 32;
  final preferredWidth = media.textScaler.scale(440).clamp(440.0, 560.0);
  return SnackBar(
    behavior: SnackBarBehavior.floating,
    width: availableWidth.clamp(1.0, preferredWidth),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    duration: duration ?? Duration(seconds: error || action != null ? 6 : 3),
    action: action,
    actionOverflowThreshold: .35,
    content: Row(
      children: [
        Icon(
          error
              ? Icons.error_outline_rounded
              : Icons.check_circle_outline_rounded,
          size: 20,
          color: error ? colors.error : colors.primary,
        ),
        const SizedBox(width: 10),
        Expanded(child: content),
      ],
    ),
  );
}

class SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? action;
  final bool collapsible;
  const SectionCard({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.action,
    this.collapsible = false,
  });

  @override
  Widget build(BuildContext context) {
    if (collapsible) {
      return Card(
        child: ExpansionTile(
          key: PageStorageKey('section-$title'),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (action != null) ...[const SizedBox(width: 8), action!],
            ],
          ),
          subtitle: subtitle == null
              ? null
              : Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
          childrenPadding: EdgeInsets.fromLTRB(
            MediaQuery.sizeOf(context).width < 600 ? 18 : 22,
            4,
            MediaQuery.sizeOf(context).width < 600 ? 18 : 22,
            22,
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_SectionBody(children: children)],
        ),
      );
    }
    return Card(
      child: Padding(
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? 18 : 22,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (action != null) ...[const SizedBox(width: 8), action!],
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 20),
            ...children,
          ],
        ),
      ),
    );
  }
}

// ExpansionTile stores a bool under its PageStorageKey. Keep the scroll
// offsets of SelectableText and TextField out of that same storage entry.
class _SectionBody extends StatefulWidget {
  final List<Widget> children;
  const _SectionBody({required this.children});

  @override
  State<_SectionBody> createState() => _SectionBodyState();
}

class _SectionBodyState extends State<_SectionBody> {
  final _bucket = PageStorageBucket();

  @override
  Widget build(BuildContext context) => PageStorage(
    bucket: _bucket,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widget.children,
    ),
  );
}

/// Shared origin for the six primary pages, measured after the navigation rail.
EdgeInsets pageInsets(double width) =>
    EdgeInsets.fromLTRB(width < 600 ? 16 : 32, 20, width < 600 ? 16 : 32, 24);

class PageHeading extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? action;
  final bool compact;
  const PageHeading({
    super.key,
    required this.title,
    required this.subtitle,
    this.action,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      bottom: compact
          ? 16
          : MediaQuery.sizeOf(context).width < 600
          ? 20
          : 28,
    ),
    child: LayoutBuilder(
      builder: (context, size) {
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: compact || MediaQuery.sizeOf(context).width < 600
                  ? Theme.of(context).textTheme.headlineSmall
                  : Theme.of(context).textTheme.headlineMedium,
            ),
            SizedBox(height: compact ? 6 : 10),
            Text(
              subtitle,
              style:
                  (compact
                          ? Theme.of(context).textTheme.bodySmall
                          : Theme.of(context).textTheme.bodyMedium)
                      ?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
            ),
          ],
        );
        if (size.maxWidth < (compact ? 340 : 460) ||
            MediaQuery.textScalerOf(context).scale(14) > (compact ? 16 : 19)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: heading),
            if (action != null) ...[const SizedBox(width: 24), action!],
          ],
        );
      },
    ),
  );
}

class SectionHeading extends StatelessWidget {
  final String title;
  final Widget? action;
  const SectionHeading({super.key, required this.title, this.action});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final text = Text(title, style: Theme.of(context).textTheme.titleLarge);
      if (size.maxWidth < 440 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.4) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            text,
            if (action != null) ...[const SizedBox(height: 8), action!],
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: text),
          if (action != null) ...[const SizedBox(width: 24), action!],
        ],
      );
    },
  );
}

class RecordBadge extends StatelessWidget {
  final String label;
  final Color? color;
  const RecordBadge({super.key, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = color ?? colors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FeedbackPanel extends StatelessWidget {
  final String message;
  final bool error;
  const FeedbackPanel({super.key, required this.message, this.error = false});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: error ? colors.errorContainer : colors.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: SelectableText(
                message,
                style: TextStyle(
                  color: error
                      ? colors.onErrorContainer
                      : colors.onSecondaryContainer,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
