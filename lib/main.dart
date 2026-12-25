import 'package:flutter/widgets.dart';

import 'src/app.dart';
import 'src/native/native_api.g.dart';

void main() {
  runApp(VimpApp(media: MediaHostApi()));
}
