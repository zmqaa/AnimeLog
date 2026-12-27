import 'package:flutter/material.dart';

enum AppAccent {
  teal('青绿', Color(0xff167a68)),
  blue('蓝色', Color(0xff3568ad)),
  violet('紫色', Color(0xff7955ab)),
  rose('玫瑰', Color(0xffad526c));

  final String label;
  final Color seed;
  const AppAccent(this.label, this.seed);
}

enum LibraryCoverSize {
  small('小'),
  medium('中'),
  large('大'),
  extraLarge('特大');

  final String label;
  const LibraryCoverSize(this.label);
}

/// Appearance is local configuration, independent of exported library data.
class AppAppearance extends ChangeNotifier {
  ThemeMode mode;
  AppAccent accent;
  LibraryCoverSize coverSize;
  final Future<void> Function(LibraryCoverSize)? persistCoverSize;
  final Future<void> Function(ThemeMode)? persist;
  final Future<void> Function(AppAccent)? persistAccent;
  bool saving = false;
  bool _disposed = false;

  AppAppearance({
    this.mode = ThemeMode.light,
    this.accent = AppAccent.teal,
    this.coverSize = LibraryCoverSize.large,
    this.persistCoverSize,
    this.persist,
    this.persistAccent,
  });

  Future<void> selectCoverSize(LibraryCoverSize value) async {
    if (saving || value == coverSize) return;
    await _save(() async {
      await persistCoverSize?.call(value);
      coverSize = value;
    });
  }

  Future<void> _save(Future<void> Function() update) async {
    saving = true;
    notifyListeners();
    try {
      await update();
    } finally {
      saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> selectAccent(AppAccent value) async {
    if (saving || value == accent) return;
    await _save(() async {
      await persistAccent?.call(value);
      accent = value;
    });
  }

  Future<void> select(ThemeMode value) async {
    if (saving || value == mode) return;
    if (value == ThemeMode.system) throw ArgumentError('只支持浅色和深色');
    await _save(() async {
      await persist?.call(value);
      mode = value;
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class AppearanceScope extends InheritedNotifier<AppAppearance> {
  const AppearanceScope({
    super.key,
    required AppAppearance appearance,
    required super.child,
  }) : super(notifier: appearance);

  static AppAppearance? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>()?.notifier;
}
