import 'package:flutter/material.dart';
import 'app.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(FullAppAdTest(state: await AppState.load()));
}

class FullAppAdTest extends StatelessWidget {
  const FullAppAdTest({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => RcaApp(state: state);
}
