import 'package:flutter/material.dart';
import 'app.dart';
import 'state/app_state.dart';
import 'state/ads_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
  runApp(FullAppAdTest(state: state));
}

class FullAppAdTest extends StatefulWidget {
  const FullAppAdTest({super.key, required this.state});
  final AppState state;
  @override
  State<FullAppAdTest> createState() => _FullAppAdTestState();
}

class _FullAppAdTestState extends State<FullAppAdTest> {
  late bool chosen;
  @override
  void initState() {
    super.initState();
    final saved = widget.state.storage.getBool('sampleAdsTestConsent:v1');
    chosen = saved != null || !AdsController.deviceTestBuild;
    AdsController.acceptDeviceSamples(saved == true);
  }

  Future<void> choose(bool accepted) async {
    await widget.state.storage.setBool('sampleAdsTestConsent:v1', accepted);
    AdsController.acceptDeviceSamples(accepted);
    if (mounted) setState(() => chosen = true);
  }

  @override
  Widget build(BuildContext context) => chosen
      ? RcaApp(state: widget.state)
      : MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            appBar: AppBar(title: const Text('SabbathLight · Sample-ad test')),
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Text(
                    'Test ads while reading',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'This is the full SabbathLight app. Google sample banners appear automatically below English or French book pages after you enable them. They stay away from reading controls.',
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Sample banners connect to Google’s ad service. They use no reading history, notes, content keywords or publisher ad units, and do not earn money. No ads appear in Kinyarwanda/Kiswahili readers, private notes, loading or empty pages.',
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Choose the app language in Settings, then open a book. You can turn sample banners off in Settings at any time.',
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => choose(true),
                    child: const Text('Enable sample banners'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => choose(false),
                    child: const Text('Continue without ads'),
                  ),
                ],
              ),
            ),
          ),
        );
}
