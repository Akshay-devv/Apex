import 'milestones.dart';
import 'insights.dart';
import 'training.dart';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'apex_ui.dart';
import 'fuel.dart' show dayOnly, quantity;
import 'health.dart' show sleepDuration;
import 'progress.dart';

String progressValue(ProgressMetric metric, double? value) {
  if (value == null) return '—';
  if (metric == ProgressMetric.sleep) return sleepDuration((value * 60).round());
  if (metric.unit == '/5') return '${quantity(value)}/5';
  return '${quantity(value)} ${metric.unit}';
}

class ProgressPage extends StatefulWidget {
  final Map<String, dynamic> data;
  final VoidCallback save, openHistory;
  const ProgressPage(this.data, this.save, this.openHistory, {super.key});
  @override
  State<ProgressPage> createState() => _ProgressPageState();
}
class _ProgressPageState extends State<ProgressPage> {
  int range = 7;
  String section = 'Overview';
  String? selected;
  bool reps = false;
  ProgressMetric metric = ProgressMetric.weight;
  ProgressStore get store => ProgressStore(widget.data);

  Future<void> logWeight([DateTime? initial]) async {
    DateTime? date = initial;
    if (date == null) {
      final today = dayOnly(DateTime.now());
      date = await showDatePicker(context: context, firstDate: DateTime(1900),
        lastDate: today, initialDate: today);
    }
    if (!mounted || date == null) return;
    final selected = date;
    final value = await showDialog<double>(
      context: context, builder: (_) => WeightDialog(store.weight(selected)),
    );
    if (!mounted || value == null) return;
    store.setWeight(selected, value);
    setState(() { metric = ProgressMetric.weight; });
    widget.save();
  }

  Future<void> removeWeight(DateTime date) async {
    final remove = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Remove weight entry?'),
      content: const Text('This removes only the selected date’s reading.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
      ],
    ));
    if (!mounted || remove != true) return;
    store.setWeight(date, null);
    setState(() {});
    widget.save();
  }

  List<Widget> comparison(ProgressReport current, ProgressReport prior) {
    final days = current.dates.length;
    final total = current.series(ProgressMetric.workouts).total!.toInt();
    final past = prior.series(ProgressMetric.workouts).total!.toInt();
    final sets = current.series(ProgressMetric.sets).total!.toInt();
    final delta = total - past;
    final insights = <String>[];
    for (final m in [ProgressMetric.sleep, ProgressMetric.protein, ProgressMetric.steps]) {
      final a = current.series(m), b = prior.series(m);
      if (a.count < 3 || b.count < 3) continue;
      final difference = a.average! - b.average!;
      if (difference.abs() < (m == ProgressMetric.sleep ? 0.1 : 1)) continue;
      insights.add('${m.label} averaged ${progressValue(m, difference.abs())} '
        '${difference > 0 ? "higher" : "lower"} across ${a.count} logged days vs ${b.count} before.'
        '${m == ProgressMetric.sleep ? " Includes manual or estimated sleep." : ""}');
    }
    return [
      display('Apex insights', 26),
      const SizedBox(height: 8),
      Text(total == 0 ? 'No saved workouts in this period.' :
        '$total workouts · $sets sets · ' + (past == 0 ? 'First active period in this comparison.' :
          delta == 0 ? 'Same session count as the previous period.' :
          '${delta.abs()} ${delta > 0 ? "more" : "fewer"} than the previous $days days.')),
      if (insights.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(insights.first),
      ],
      ApexDisclosure('Compare periods', [
        for (final m in [ProgressMetric.workouts,ProgressMetric.sets,ProgressMetric.volume,
          ProgressMetric.sleep,ProgressMetric.protein,ProgressMetric.steps])
          compareRow(m,current.series(m),prior.series(m)),
        const Text('Totals for training. Other averages use recorded days only. Sleep may include phone estimates.'),
      ], subtitle: days == 7 ? 'Last 7 days vs previous 7 days' : 'Previous $days days'),
    ];
  }

  Widget compareRow(ProgressMetric m,ProgressSeries current,ProgressSeries prior) {
    String label(ProgressSeries s) => m.training ? progressValue(m,s.total) :
      s.count == 0 ? 'No data' : '${progressValue(m,s.average)} (${s.count}d)';
    return ListTile(contentPadding: EdgeInsets.zero,title: Text(m.label),
      subtitle: Text('Now  ${label(current)}   /   Before  ${label(prior)}'));
  }

  Widget consistency(ProgressSeries workouts) {
    final days = workouts.points;
    final offset = days.first.date.weekday - 1;
    final active = days.where((p) => p.value! > 0).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      display('Consistency',25),
      Text('$active training days · Tap a date for details'),
      const SizedBox(height: 8),
      SingleChildScrollView(scrollDirection: Axis.horizontal, reverse: true,
        child: Row(children: [
          Column(children: [for (final d in 'MTWTFSS'.split(''))
            SizedBox(height: 23,width: 22,child: Center(child: Text(d)))]),
          for (int week=0; week*7 < days.length+offset; week++)
            Column(children: [
              for (int i=0;i<7;i++)
                cell(days,week*7+i-offset),
            ]),
        ])),
      const Text('Orange marks logged sessions. Blank dates include rest days.'),
    ]);
  }

  Widget cell(List<ProgressPoint> days,int index) {
    if (index<0 || index>=days.length) return const SizedBox.square(dimension:23);
    final point = days[index];
    final n = point.value!.toInt();
    return Tooltip(triggerMode: TooltipTriggerMode.tap,
      message: '${MaterialLocalizations.of(context).formatMediumDate(point.date)} · $n sessions',
      child: Container(width:19,height:19,margin:const EdgeInsets.all(2),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(3),
          color: n>0 ? flame : Theme.of(context).colorScheme.surfaceContainerHighest),
        child:n>0 ? const Icon(Icons.check,size:13,color:Colors.black) : null));
  }

  List<Widget> strength(StrengthLog log) {
    if (log.exercises.isEmpty) return [const Text('Save a workout or select a longer range to see strength trends.')];
    final exercise = log.exercises[selected] ?? log.exercises.values.first;
    final items = log.records(exercise);
    final byLoad = exercise.weighted && !reps;
    final chart = ProgressSeries(ProgressMetric.weight, [
      for (final (day,entry) in items)
        ProgressPoint(day,byLoad ? recordedLoad(entry) : recordedCount(entry)?.toDouble()),
    ]);
    final groups = log.counts.entries.toList()..sort((a,b) => b.value.compareTo(a.value));
    return [
      DropdownButton<String>(isExpanded:true,value:exercise.key,
        items:[for (final e in log.exercises.values)
          DropdownMenuItem(value:e.key,child:Text('${e.name} · ${e.unit}',overflow:TextOverflow.ellipsis))],
        onChanged:(v) => setState(() { selected=v; reps=false; })),
      if (exercise.weighted) Wrap(spacing:8,children:[
        ChoiceChip(label:Text(exercise.unit),selected: !reps,onSelected:(_)=>setState(()=>reps=false)),
        ChoiceChip(label:const Text('Reps'),selected:reps,onSelected:(_)=>setState(()=>reps=true)),
      ]),
      if (items.isNotEmpty) ...[
        const ApexSectionLabel('Latest session · best set'),
        display(exerciseSummary(items.last.$2),29),
        if (items.length>1)
          Text('Started this range at ${exerciseSummary(items.first.$2)}.')
        else const Text('Log another session to compare your performance.'),
        if (exercise.unit=='Assistance (kg)') const Text('Lower assistance means less support.'),
        gap,
        TrendView(chart, label: exercise.name),
        Text('Best set per session · ${byLoad ? exercise.unit : exercise.unit == "Seconds" ? "seconds" : "reps"}'),
        ApexDisclosure('Recent best sets',[
          for(final (date,entry) in items.reversed.take(5))
            ListTile(title:Text(MaterialLocalizations.of(context).formatMediumDate(date)),
              subtitle:Text(exerciseSummary(entry))),
        ]),
      ],
      gap,
      display('Sets by muscle',25),
      const Text('One primary group per set. Unrecognised exercises appear under Other.'),
      for(final group in groups) ...[
        const SizedBox(height:12),
        Row(children:[Expanded(child:Text(group.key)),Text('${group.value} sets')]),
        ApexTargetBar(group.value.toDouble(),groups.first.value.toDouble(),group.key),
      ],
    ];
  }

  Widget statistic(String title, String value, String detail) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title),
      const SizedBox(height: 4),
      FittedBox(fit: BoxFit.scaleDown, child: display(value, 29)),
      Text(detail, style: const TextStyle(fontSize: 12)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final report = ProgressReport(widget.data, now, range);
    final series = report.series(metric);
    final weights = report.series(ProgressMetric.weight);
    final workout = report.series(ProgressMetric.workouts);
    final protein = report.series(ProgressMetric.protein);
    final sleep = report.series(ProgressMetric.sleep);
    final steps = report.series(ProgressMetric.steps);
    final change = weights.change;
    final log = StrengthLog(widget.data['history'] as List? ?? [], report.dates.first, now);
    final prior = ProgressReport(widget.data, DateTime(now.year,now.month,now.day-range),range);
    final recent = store.latestWeight(now);
    final first = report.dates.first;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: display('Progress', 43)),
        TextButton(onPressed: widget.openHistory, child: const Text('Workout history')),
      ]),
      const Divider(),
      Wrap(spacing: 6, children: [
        for (final label in ['Overview','Strength','Trends'])
          ChoiceChip(label: Text(label), selected: section == label, showCheckmark: false,
            onSelected: (_) => setState(() => section = label)),
      ]),
      const SizedBox(height: 10),
      SegmentedButton<int>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 7, label: Text('7 days')),
          ButtonSegment(value: 30, label: Text('30 days')),
          ButtonSegment(value: 90, label: Text('90 days')),
          ButtonSegment(value: 365, label: Text('1 year')),
        ],
        selected: {range},
        onSelectionChanged: (value) => setState(() => range = value.first),
      ),
      const SizedBox(height: 8),
      Text('${MaterialLocalizations.of(context).formatShortDate(first)} to '
        '${MaterialLocalizations.of(context).formatShortDate(now)}'),
      gap,
      if (section == 'Strength') ...strength(log)
      else if (section == 'Overview') ...[
      ...comparison(report, prior),
      OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>Milestones(widget.data,widget.save))),icon:const Icon(Icons.flag_outlined),label:const Text("Milestones")),
      gap,
      action('Log weight', () => logWeight()),
      gap,
      consistency(workout),
      gap,
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: statistic('LATEST WEIGHT', recent == null ? '—' : '${quantity(recent)} kg',
          change == null ? '${weights.count} readings in range' :
            '${change > 0 ? '+' : ''}${quantity(change)} kg across recorded dates')),
        Expanded(child: statistic('WORKOUTS', progressValue(ProgressMetric.workouts, workout.total),
          '$range-day period')),
      ]),
      const Divider(),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: statistic('AVG PROTEIN', progressValue(ProgressMetric.protein, protein.average),
          '${protein.count}/$range days logged')),
        Expanded(child: statistic('AVG SLEEP', progressValue(ProgressMetric.sleep, sleep.average),
          '${sleep.count}/$range nights • manual or estimated')),
      ]),
      const Divider(),
      statistic('AVG STEPS', progressValue(ProgressMetric.steps, steps.average),
        '${steps.count}/$range days recorded'),
      gap,
      ] else ...[
      const Text('TREND'),
      DropdownButtonFormField<ProgressMetric>(
        initialValue: metric, key: ValueKey(metric),
        isExpanded: true,
        items: [for (final item in ProgressMetric.values) DropdownMenuItem(
          value: item, child: Text(item.label, overflow: TextOverflow.ellipsis))],
        onChanged: (value) { if (value != null) setState(() => metric = value); },
      ),
      gap,
      if (series.count == 0)
        const Padding(padding: EdgeInsets.symmetric(vertical: 24),
          child: Text('No entries for this metric in the selected period.'))
      else ...[
        Row(children: [
          Expanded(child: display(
            metric.training ? progressValue(metric, series.total) :
            metric == ProgressMetric.weight ? progressValue(metric, series.recorded.last.value) :
            progressValue(metric, series.average), 34)),
          Text(metric.training ? 'TOTAL' : metric == ProgressMetric.weight ? 'LATEST' : 'AVG\nLOGGED DAYS',
            textAlign: TextAlign.end),
        ]),
        const SizedBox(height: 12),
        TrendView(series),
        Text(metric.training ? 'Zero means no logged records; not necessarily a rest day.' :
          '${series.count} of $range days recorded. Gaps are missing entries, not zero.'),
        if (metric == ProgressMetric.sleep) const Text('Includes phone-inactivity estimates; these are not measured sleep.'),
        if (metric == ProgressMetric.volume) const Text('Load × reps as entered. Per-hand weights are not doubled; bodyweight, assistance and timed sets excluded.'),
        if (metric == ProgressMetric.energy || metric == ProgressMetric.protein ||
            metric == ProgressMetric.carbs || metric == ProgressMetric.fat)
          const Text('Food diary totals may represent partial days.'),
        if (metric == ProgressMetric.weight) const Text('Only dated weigh-ins are shown, not the original profile weight.'),
        const SizedBox(height: 8),
        ExpansionTile(title: const Text('Daily values'), children: [
          for (final p in series.points.reversed)
            ListTile(contentPadding: EdgeInsets.zero,
              title: Text(MaterialLocalizations.of(context).formatMediumDate(p.date)),
              subtitle: p.source == null ? null : Text(p.source!),
              trailing: Text(progressValue(metric, p.value))),
        ]),
      ],
      gap,
      const Divider(),
      ],
      if (section != 'Strength') ...[
      display('Weight history', 25),
      if (weights.count == 0) const Text('Log a dated weigh-in to begin.'),
      for (final p in weights.recorded.reversed)
        ListTile(contentPadding: EdgeInsets.zero, onTap: () => logWeight(p.date),
          title: Text(MaterialLocalizations.of(context).formatMediumDate(p.date)),
          subtitle: Text(progressValue(ProgressMetric.weight, p.value)),
          trailing: IconButton(tooltip: 'Delete weight', icon: const Icon(Icons.delete_outline),
            onPressed: () => removeWeight(p.date))),
      ],
    ]);
  }
}

class TrendView extends StatelessWidget {
  final ProgressSeries series;
  final String? label;
  const TrendView(this.series, {this.label, super.key});
  @override
  Widget build(BuildContext context) {
    final values = series.recorded.map((p) => p.value!).toList();
    if (values.isEmpty) return const SizedBox.shrink();
    final min = values.reduce(math.min);
    final max = values.reduce(math.max);
    final weight = series.metric == ProgressMetric.weight;
    final upper = weight ? (max == min ? max + 1 : max) : math.max(1.0, max);
    final lower = weight ? (min == max ? math.max(0.0, min - 1) : min) : 0.0;
    final local = MaterialLocalizations.of(context);
    return Column(children: [
      Row(children: [
        SizedBox(width: 52, height: 164, child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(quantity(upper), style: const TextStyle(fontSize: 10)),
            Text(quantity((upper + lower) / 2), style: const TextStyle(fontSize: 10)),
            Text(quantity(lower), style: const TextStyle(fontSize: 10))],
        )),
        Expanded(child: Semantics(label: '${label ?? series.metric.label} trend for ${series.count} recorded days.',
          child: CustomPaint(size: const Size(double.infinity, 164),
            painter: TrendPainter(series, lower, upper, Theme.of(context).colorScheme.outlineVariant)))),
      ]),
      Row(children: [
        const SizedBox(width: 52),
        Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(local.formatShortDate(series.points.first.date), style: const TextStyle(fontSize: 10)),
          Text(local.formatShortDate(series.points.last.date), style: const TextStyle(fontSize: 10)),
        ])),
      ]),
    ]);
  }
}

class TrendPainter extends CustomPainter {
  final ProgressSeries series;
  final double lower, upper;
  final Color gridColor;
  const TrendPainter(this.series, this.lower, this.upper, this.gridColor);
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = gridColor..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = 5.0 + (size.height - 10) * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final paint = Paint()..color = flame;
    final step = size.width / series.points.length;
    Offset? previous;
    for (var i = 0; i < series.points.length; i++) {
      final p = series.points[i];
      if (p.value == null) continue;
      final y = 5.0 + (size.height - 10) * (1.0 - ((p.value! - lower) / (upper - lower)).clamp(0.0, 1.0).toDouble());
      final x = step * (i + 0.5);
      if (series.metric == ProgressMetric.weight) {
        final current = Offset(x, y);
        if (previous != null) canvas.drawLine(previous, current, paint..strokeWidth = 2);
        canvas.drawCircle(current, 3.5, paint);
        previous = current;
      } else {
        canvas.drawRect(Rect.fromLTRB(x - step * .35, y, x + step * .35, size.height - 5), paint);
      }
    }
  }
  @override
  bool shouldRepaint(covariant TrendPainter oldDelegate) => true;
}

class WeightDialog extends StatefulWidget {
  final double? previous;
  const WeightDialog(this.previous, {super.key});
  @override
  State<WeightDialog> createState() => _WeightDialogState();
}
class _WeightDialogState extends State<WeightDialog> {
  final form = GlobalKey<FormState>();
  late String input = widget.previous?.toString() ?? '';
  double? parse(String? s) {
    final value = double.tryParse(s?.trim() ?? '');
    return value != null && value.isFinite && value > 0 && value <= 1000 ? value : null;
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Body weight'),
    content: Form(key: form, child: TextFormField(
      key: const ValueKey('weight-reading'), initialValue: input,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(labelText: 'Weight (kg)'),
      onChanged: (v) => input = v,
      validator: (v) => parse(v) == null ? 'Enter a valid weight in kg' : null,
    )),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: () {
        if (form.currentState!.validate()) Navigator.pop(context, parse(input));
      }, child: const Text('Save weight')),
    ],
  );
}
