import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'home.dart';
import 'look.dart';
import 'native/native.dart';

class VimpApp extends StatelessWidget {
  const VimpApp({required this.native, super.key});

  final Native native;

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
      home: Home(native: native),
    );
  }
}
