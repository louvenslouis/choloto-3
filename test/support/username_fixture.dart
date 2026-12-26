import 'dart:async';

import 'package:choloto/services/public_username.dart';
import 'package:flutter_test/flutter_test.dart';

class TestUsername extends Fake implements PublicUsername {
  final changes = StreamController<String?>.broadcast();

  @override
  Stream<String?> watch() => changes.stream;
}
