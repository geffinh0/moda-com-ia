import 'package:material_ui/material_ui.dart';

import 'couture/photos.dart';
import 'couture/tokens.dart';
import 'experiments/e01_creative_canvas.dart';
import 'experiments/e02_gesture_lab.dart';
import 'experiments/e03_shader_lab.dart';
import 'experiments/e04_motion_lab.dart';
import 'experiments/e05_editorial_lab.dart';
import 'experiments/e06_interactive_wardrobe.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // ~600 KB of photos and scans, decoded once so Canvas code can draw them
  // synchronously. Anything that fails falls back to vectors / flat colour.
  await PhotoBank.loadAll();
  runApp(const CoutureLabApp());
}

class Experiment {
  const Experiment(this.number, this.title, this.question, this.builder);
  final String number;
  final String title;
  final String question;
  final WidgetBuilder builder;
}

final experiments = <Experiment>[
  Experiment('01', 'Creative Canvas', 'O cartão do dia como mesa de corte', (_) => const CreativeCanvasLab()),
  Experiment('02', 'Gesture Lab', 'Montar o look com as mãos', (_) => const GestureLab()),
  Experiment('03', 'Shader Lab', 'Tecido, corte e toque na GPU', (_) => const ShaderLab()),
  Experiment('04', 'Motion Lab', 'Movimento que explica o look', (_) => const MotionLab()),
  Experiment('05', 'Editorial Lab', 'Ritmo de revista no celular', (_) => const EditorialLab()),
  Experiment('06', 'Interactive Wardrobe', 'O look na mesa, o armário na arara', (_) => const InteractiveWardrobeLab()),
];

/// Opens an experiment directly (`?e=3` on web) — used by the screenshot
/// scripts and handy for reviews.
int? _initialExperiment() {
  final e = int.tryParse(Uri.base.queryParameters['e'] ?? '');
  return e != null && e >= 1 && e <= experiments.length ? e : null;
}

class CoutureLabApp extends StatelessWidget {
  const CoutureLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    final initial = _initialExperiment();
    return MaterialApp(
      title: 'Couture Lab',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Couture.obsidian,
        fontFamily: CoutureFonts.sans,
        colorScheme: const ColorScheme.dark(primary: Couture.brassText, surface: Couture.obsidian, onSurface: Couture.bone),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Couture.brass.withValues(alpha: 0.12),
      ),
      home: initial == null ? const LabIndex() : experiments[initial - 1].builder(context),
    );
  }
}

Route<void> _labRoute(WidgetBuilder builder) => PageRouteBuilder(
      transitionDuration: CoutureMotion.settle,
      reverseTransitionDuration: CoutureMotion.quick * 1.5,
      pageBuilder: (context, a, b) => builder(context),
      transitionsBuilder: (context, a, b, child) {
        if (CoutureMotion.reduced(context)) return FadeTransition(opacity: a, child: child);
        final curved = CurvedAnimation(parent: a, curve: CoutureMotion.enter, reverseCurve: CoutureMotion.exit);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    );

class LabIndex extends StatelessWidget {
  const LabIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
          children: [
            Semantics(header: true, child: Text('Couture\nLab', style: didone(64, color: Couture.bone, height: 0.88))),
            const SizedBox(height: 14),
            Text('Experimentos de interface para o Personal Stylist AI. Cada um responde uma pergunta; '
                'os resultados decidem o que entra no app.',
                style: sans(14, color: Couture.stone, height: 1.45)),
            const SizedBox(height: 28),
            for (final e in experiments) _IndexRow(e),
          ],
        ),
      ),
    );
  }
}

class _IndexRow extends StatelessWidget {
  const _IndexRow(this.e);
  final Experiment e;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Experimento ${e.number}, ${e.title}: ${e.question}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => Navigator.of(context).push(_labRoute(e.builder)),
        child: Container(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Couture.brass, width: 0.6))),
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 34, child: Text(e.number, style: sans(12, color: Couture.brassText, weight: FontWeight.w700))),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.title, style: didone(27, color: Couture.bone, height: 1.0)),
                    const SizedBox(height: 4),
                    Text(e.question, style: sans(13, color: Couture.stone)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
