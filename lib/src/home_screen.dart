import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'engine/engine_api.g.dart';

typedef LoadEngineInfo = Future<EngineInfo> Function();

/// A placeholder that shows the app can reach its native video code.
class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.loadEngineInfo, super.key});

  final LoadEngineInfo loadEngineInfo;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Future<EngineInfo> _engineInfo = widget.loadEngineInfo();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(strings.appTitle, style: textTheme.displaySmall),
                const SizedBox(height: 16),
                Text(
                  strings.homeComingSoon,
                  style: textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FutureBuilder(
                  future: _engineInfo,
                  builder: (context, snapshot) {
                    final info = snapshot.data;
                    if (info == null && !snapshot.hasError) {
                      return const CircularProgressIndicator();
                    }
                    return Text(
                      info == null
                          ? strings.engineUnavailable
                          : strings.engineReady(info.media3Version),
                      style: textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
