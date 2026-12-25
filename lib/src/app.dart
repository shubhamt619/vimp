import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'home_screen.dart';

class VimpApp extends StatelessWidget {
  const VimpApp({required this.loadEngineInfo, super.key});

  final LoadEngineInfo loadEngineInfo;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFC8F169),
          brightness: Brightness.dark,
        ),
      ),
      home: HomeScreen(loadEngineInfo: loadEngineInfo),
    );
  }
}
