import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';

class StartScreen extends StatelessWidget {
  const StartScreen({
    required this.onChoose,
    required this.onBrand,
    this.notice,
    super.key,
  });

  /// Shown in place of the usual help.
  final String? notice;
  final VoidCallback onChoose;
  final VoidCallback onBrand;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: ScreenBody(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Look.edge, 10, 8, 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ExcludeSemantics(child: VimpMark(height: 28)),
                    const SizedBox(width: 10),
                    Text(strings.appTitle, style: text.titleLarge),
                  ],
                ),
                TextButton(onPressed: onBrand, child: Text(strings.yourBrand)),
              ],
            ),
          ),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 140),
              margin: const EdgeInsets.only(bottom: 24),
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/images/start.webp'),
                  fit: BoxFit.cover,
                  alignment: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Look.edge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(strings.startHeadline, style: text.headlineLarge),
                ),
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: notice != null,
                  child: Text(
                    notice ?? strings.startHelp,
                    style: text.bodyLarge,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Look.edge,
              0,
              Look.edge,
              Look.edge,
            ),
            child: FilledButton(
              onPressed: onChoose,
              child: Text(strings.chooseMedia, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }
}
