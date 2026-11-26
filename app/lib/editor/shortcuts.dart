import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

SingleActivator commandShortcut(LogicalKeyboardKey key, {bool shift = false}) {
  return SingleActivator(
    key,
    control: !Platform.isMacOS,
    meta: Platform.isMacOS,
    shift: shift,
  );
}

String commandLabel(String keys) {
  return Platform.isMacOS ? 'Cmd+$keys' : 'Ctrl+$keys';
}
