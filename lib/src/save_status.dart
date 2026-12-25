import 'native/native_api.g.dart';

/// One video or photo after a save, either finished or not saved.
typedef SaveResult = ({MediaItem item, int number, ExportOutcome outcome});

extension SaveResults on SaveStatus {
  /// Everything that was tried. Finished ones show the new file.
  List<SaveResult> get tried => [
    for (final (index, result) in results.indexed)
      if (result.outcome != ExportOutcome.cancelled)
        (
          item: switch (result.uri) {
            final uri? => MediaItem(uri: uri, kind: items[index].kind),
            null => items[index],
          },
          number: index + 1,
          outcome: result.outcome,
        ),
  ];

  List<MediaItem> get saved => [
    for (final result in tried)
      if (result.outcome == ExportOutcome.saved) result.item,
  ];

  bool get savedNothing => saved.isEmpty;
}
