import 'package:flutter/material.dart';
import '../../../../core/widgets/waveform_motif.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.waves,
              size: 68,
              color: Theme.of(context).colorScheme.primary,
            ),
            const WaveformMotif(height: 60),
            Text(
              'Küçük ritimler, kalıcı değişim.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            const Text(
              'Alışkanlıklarını oluştur, her gün tek dokunuşla işaretle ve tutarlılığını sakin bir görünümde izle.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 36),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onDone,
                child: const Text('Başla'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
