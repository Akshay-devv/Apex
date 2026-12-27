import 'package:material_ui/material_ui.dart';

const flame = Color(0xffff501d);
const gap = SizedBox(height: 22);

Widget display(String s, [double size = 36]) => Text(
  s.toUpperCase(),
  style: TextStyle(fontFamily: 'Anton', fontSize: size, height: 1.16),
);
Widget action(String s, VoidCallback press) => FilledButton(
  style: FilledButton.styleFrom(
    backgroundColor: flame,
    foregroundColor: Colors.black,
    shape: const RoundedRectangleBorder(),
    minimumSize: const Size(0, 52),
  ),
  onPressed: press,
  child: display(s, 19),
);

// Shared, restrained components for the diary and settings screens.
class ApexDisclosure extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  const ApexDisclosure(this.title, this.children, {this.subtitle, super.key});

  @override
  Widget build(BuildContext context) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(bottom: 12),
    shape: const Border(),
    collapsedShape: const Border(),
    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
    subtitle: subtitle == null ? null : Text(subtitle!),
    children: children,
  );
}

class ApexSectionLabel extends StatelessWidget {
  final String label;
  const ApexSectionLabel(this.label, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 4),
    child: Text(label.toUpperCase(), style: Theme.of(context).textTheme.labelMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      letterSpacing: 1.4, fontWeight: FontWeight.w700,
    )),
  );
}

/// An optional user-defined target. Full bars cap at 100%, while the
/// accompanying labels report the actual totals, including above-target values.
class ApexTargetBar extends StatelessWidget {
  final double amount, target;
  final String label;
  const ApexTargetBar(this.amount, this.target, this.label, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 2),
    child: LinearProgressIndicator(
      value: target > 0 ? (amount / target).clamp(0.0, 1.0).toDouble() : 0.0,
      minHeight: 4, color: flame, semanticsLabel: label,
    ),
  );
}
