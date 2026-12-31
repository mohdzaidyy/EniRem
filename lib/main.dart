import 'package:flutter/widgets.dart';

import 'app/app.dart';
import 'modules/auth/auth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeEniRemFirebase();
  runApp(const BoutiqueApp());
}
