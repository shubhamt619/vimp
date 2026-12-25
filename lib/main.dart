import 'package:flutter/widgets.dart';

import 'src/app.dart';
import 'src/engine/engine_api.g.dart';

void main() {
  runApp(VimpApp(loadEngineInfo: EngineHostApi().getEngineInfo));
}
