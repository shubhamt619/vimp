import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// The app's colours. [signal] marks the thing to tap next, and nothing else.
abstract final class Look {
  static const ink = Color(0xFF17181A);
  static const paper = Color(0xFFFFFFFF);
  static const signal = Color(0xFFFFC700);
  static const quiet = Color(0xFF5C6166);
  static const line = Color(0xFFD3D7DA);
  static const well = Color(0xFFF1F2F3);

  static const edge = 20.0;
  static const corner = BorderRadius.all(Radius.circular(10));
}

ThemeData vimpTheme() {
  const text = TextTheme(
    headlineLarge: TextStyle(
      fontSize: 40,
      height: 1.05,
      letterSpacing: 0,
      fontWeight: FontWeight.w700,
    ),
    titleLarge: TextStyle(
      fontSize: 22,
      height: 1.2,
      letterSpacing: 0,
      fontWeight: FontWeight.w700,
    ),
    bodyLarge: TextStyle(
      fontSize: 19,
      height: 1.35,
      letterSpacing: 0,
      fontWeight: FontWeight.w500,
    ),
    bodyMedium: TextStyle(
      fontSize: 16,
      height: 1.35,
      letterSpacing: 0,
      fontWeight: FontWeight.w500,
    ),
    labelLarge: TextStyle(
      fontSize: 20,
      height: 1.2,
      letterSpacing: 0,
      fontWeight: FontWeight.w700,
    ),
  );
  const buttonSize = Size.fromHeight(60);
  const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
  const buttonShape = RoundedRectangleBorder(borderRadius: Look.corner);
  final buttonText = text.labelLarge?.copyWith(
    fontFamily: 'Barlow Semi Condensed',
  );
  return ThemeData(
    colorScheme: const ColorScheme.light(
      primary: Look.signal,
      onPrimary: Look.ink,
      surface: Look.paper,
      onSurface: Look.ink,
      outline: Look.line,
    ),
    scaffoldBackgroundColor: Look.paper,
    fontFamily: 'Barlow Semi Condensed',
    textTheme: text.apply(bodyColor: Look.ink, displayColor: Look.ink),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        padding: buttonPadding,
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Look.ink,
        side: const BorderSide(color: Look.ink, width: 2),
        minimumSize: buttonSize,
        padding: buttonPadding,
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Look.ink,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: buttonShape,
        textStyle: text.bodyMedium?.copyWith(
          fontFamily: 'Barlow Semi Condensed',
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.underline,
        ),
      ),
    ),
  );
}

/// Fills the screen, and scrolls when large text leaves too little room.
class ScreenBody extends StatelessWidget {
  const ScreenBody({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// The bar at the top of a screen, usually with a button to leave it.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle({required this.title, this.onClose, super.key});

  final String title;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        onClose == null ? Look.edge : 8,
        8,
        Look.edge,
        8,
      ),
      child: Row(
        children: [
          if (onClose != null) ...[
            IconButton(
              onPressed: onClose,
              tooltip: AppLocalizations.of(context).close,
              icon: const Icon(Icons.close, size: 28),
            ),
            const SizedBox(width: 4),
          ] else
            const SizedBox(height: 48),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
          ),
        ],
      ),
    );
  }
}

/// The app's mark: a video frame with a logo in its corner.
class VimpMark extends StatelessWidget {
  const VimpMark({required this.height, super.key});

  final double height;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(height * 37 / 47, height),
      painter: const _MarkPainter(),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / 47);
    final ink = Paint()..color = Look.ink;
    canvas.drawRRect(
      RRect.fromLTRBR(2.5, 2.5, 34.5, 44.5, const Radius.circular(4)),
      Paint()
        ..color = Look.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(16, 29.5, 28, 38, const Radius.circular(1.5)),
      ink,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}

/// Buttons side by side, of which one is chosen.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    required this.options,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  /// Each option with its label.
  final Map<T, String> options;
  final T selected;

  /// Null while the choice can't be changed.
  final ValueChanged<T>? onSelect;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      for (final MapEntry(key: option, value: label) in options.entries)
        Expanded(
          child: Semantics(
            button: true,
            selected: option == selected,
            inMutuallyExclusiveGroup: true,
            enabled: onSelect != null,
            child: _Box(
              label: label,
              on: option == selected,
              onTap: onSelect == null ? null : () => onSelect!(option),
            ),
          ),
        ),
    ],
  );
}

/// A button that is either on, with a tick, or off.
class ToggleBox extends StatelessWidget {
  const ToggleBox({
    required this.label,
    required this.on,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    toggled: on,
    excludeSemantics: true,
    onTap: onTap,
    child: _Box(label: label, on: on, ticked: on, onTap: onTap),
  );
}

class _Box extends StatelessWidget {
  const _Box({
    required this.label,
    required this.on,
    required this.onTap,
    this.ticked = false,
  });

  final String label;
  final bool on;
  final bool ticked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: on ? Look.ink : Look.paper,
    shape: RoundedRectangleBorder(
      borderRadius: Look.corner,
      side: BorderSide(color: on ? Look.ink : Look.line, width: 2),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            if (ticked) const Icon(Icons.check, size: 20, color: Look.signal),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: on ? Look.paper : Look.quiet,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
