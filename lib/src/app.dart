import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'home.dart';
import 'look.dart';
import 'native/native_api.g.dart';

class VimpApp extends StatelessWidget {
  const VimpApp({required this.media, super.key});

  final MediaHostApi media;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: vimpTheme(),
      home: Home(media: media),
    );
  }
}
