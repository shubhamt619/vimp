import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vimp/src/app.dart';
import 'package:vimp/src/engine/engine_api.g.dart';

const _channel = BasicMessageChannel<Object?>(
  'dev.flutter.pigeon.vimp.EngineHostApi.getEngineInfo',
  EngineHostApi.pigeonChannelCodec,
);

void _answerNativeCallWith(WidgetTester tester, Object? reply) {
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
    _channel,
    (_) async => reply,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(_channel, null),
  );
}

void main() {
  testWidgets('shows the Media3 version sent by the native code', (
    tester,
  ) async {
    _answerNativeCallWith(tester, <Object?>[
      EngineInfo(media3Version: '1.2.3', androidSdk: 36),
    ]);

    await tester.pumpWidget(
      VimpApp(loadEngineInfo: EngineHostApi().getEngineInfo),
    );
    await tester.pumpAndSettle();

    expect(find.text('Video engine ready (Media3 1.2.3)'), findsOneWidget);
  });

  testWidgets('explains what to do when the native code fails', (tester) async {
    _answerNativeCallWith(tester, <Object?>['error', 'It broke', null]);

    await tester.pumpWidget(
      VimpApp(loadEngineInfo: EngineHostApi().getEngineInfo),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'The video engine did not start. Close the app and open it again.',
      ),
      findsOneWidget,
    );
  });
}
