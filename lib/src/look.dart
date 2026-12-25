import 'package:material_ui/material_ui.dart';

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
        minimumSize: const Size.fromHeight(60),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: const RoundedRectangleBorder(borderRadius: Look.corner),
        textStyle: text.labelLarge?.copyWith(
          fontFamily: 'Barlow Semi Condensed',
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
