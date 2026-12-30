import 'package:flutter/services.dart';
import 'coaching.dart';
import 'week.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'apex_ui.dart';
import 'training.dart';

class RoutineEditor extends StatefulWidget {
  final Routine routine;
  final List<ExerciseSpec> library;
  final List? logged;
  const RoutineEditor(this.routine, this.library, {this.logged, super.key});

  @override
  State<RoutineEditor> createState() => _RoutineEditorState();
}

class _RoutineEditorState extends State<RoutineEditor> {
  late final title = TextEditingController(
    text: widget.routine.rest ? '' : widget.routine.title,
  );
  late final moves = List<ExerciseSpec>.of(widget.routine.exercises);
  late bool rest = widget.routine.rest;
  String? error;

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  Future<void> addExercise([int? replace]) async {
    final exercise = await Navigator.of(context).push<ExerciseSpec>(
      MaterialPageRoute(
        builder: (_) => ExercisePicker(widget.library),
      ),
    );
    if (exercise == null || !mounted) return;
    setState(() {
      if (moves.any((e) => e.key == exercise.key)) {
        error = 'That exercise is already in this workout.';
        return;
      }
      if (replace == null) { moves.add(exercise); } else { moves[replace] = exercise; }
      error = null;
    });
  }

  bool locked(ExerciseSpec exercise) =>
      setsFor(widget.logged ?? [], exercise).isNotEmpty;

  void reorder(int from, int to) {
    setState(() {
      final exercise = moves.removeAt(from);
      moves.insert(to, exercise);
    });
  }

  void finish() {
    final name = title.text.trim();
    if (!rest && (name.isEmpty || moves.isEmpty)) {
      setState(() => error = 'Enter a workout name and add at least one exercise.');
      return;
    }
    Navigator.of(context).pop(
      Routine(
        widget.routine.day,
        rest ? 'Rest' : name,
        rest ? <ExerciseSpec>[] : List<ExerciseSpec>.of(moves),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.logged == null ? 'Edit programme' : 'Edit workout')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.logged != null)
            const Text('Exercises with logged sets can be moved. Remove their sets first to replace or delete them.')
          else ...[
          display('Edit ${const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][widget.routine.day - 1]}'),
          gap,
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Rest day'),
            value: rest,
            onChanged: (value) => setState(() {
              rest = value;
              error = null;
            }),
          ),
          ],
          if (!rest) ...[
            if (widget.logged == null) TextField(
              controller: title,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Workout name'),
            ),
            gap,
            display('Exercises', 26),
            if (moves.isEmpty) const Text('Add your first exercise.'),
            for (final (i, exercise) in moves.indexed) ...[
              const Divider(),
              Row(
                children: [
                  Text('${i + 1}'),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(exercise.name), Text(exercise.unit)],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Move exercise up',
                    onPressed: i == 0 ? null : () => reorder(i, i - 1),
                    icon: const Icon(Icons.keyboard_arrow_up),
                  ),
                  IconButton(
                    tooltip: 'Move exercise down',
                    onPressed: i == moves.length - 1
                        ? null
                        : () => reorder(i, i + 1),
                    icon: const Icon(Icons.keyboard_arrow_down),
                  ),
                  if (locked(exercise))
                    const Icon(Icons.lock_outline, size: 20)
                  else
                    PopupMenuButton<String>(
                      tooltip: 'Edit ${exercise.name}',
                      onSelected: (choice) {
                        if (choice == 'swap') {
                          addExercise(i);
                        } else {
                          setState(() => moves.removeAt(i));
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'swap', child: Text('Replace exercise')),
                        PopupMenuItem(value: 'remove', child: Text('Remove exercise')),
                      ],
                    ),
                ],
              ),
            ],
            const Divider(),
            OutlinedButton.icon(
              onPressed: () => addExercise(),
              icon: const Icon(Icons.add),
              label: const Text('Add exercise'),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          gap,
          action(widget.logged == null ? 'Save programme' : 'Apply changes', finish),
        ],
      ),
    ),
  );
}

class ExercisePicker extends StatefulWidget {
  final List<ExerciseSpec> library;
  const ExercisePicker(this.library, {super.key});

  @override
  State<ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<ExercisePicker> {
  final search = TextEditingController();
  String customUnit = 'kg';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = search.text.trim();
    final matches = widget.library
        .where((e) => e.name.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Exercise library')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            display('Find exercise'),
            gap,
            TextField(
              controller: search,
              maxLength: 60,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Search or enter a new exercise',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            if (query.isNotEmpty) ...[
              gap,
              display('Create custom', 23),
              DropdownButton<String>(
                value: customUnit,
                isExpanded: true,
                items: [
                  for (final unit in exerciseUnits)
                    DropdownMenuItem(value: unit, child: Text(unit)),
                ],
                onChanged: (value) => setState(() => customUnit = value!),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(
                  ExerciseSpec(query, customUnit),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Add custom exercise'),
              ),
            ],
            const Divider(),
            for (final exercise in matches)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(exercise.name),
                subtitle: Text(exercise.unit),
                trailing: const Icon(Icons.add),
                onTap: () => Navigator.of(context).pop(exercise),
              ),
            if (matches.isEmpty) const Text('No matching exercises.'),
          ],
        ),
      ),
    );
  }
}

class Workout extends StatefulWidget {
  final Map w;
  final List history;
  final VoidCallback save;
  final ValueChanged<bool> finish;
  final int? slot;
  final Map preferences;
  final List<ExerciseSpec> library;
  final ValueChanged<Routine>? updateProgramme;
  const Workout(this.w, this.history, this.save, this.finish, {
    this.preferences=const {},this.slot, this.library = const [], this.updateProgramme, super.key});

  @override
  State<Workout> createState() => _WorkoutState();
}

class _WorkoutState extends State<Workout> {
  final kg = TextEditingController(), count = TextEditingController();
  String? error;
  Map? editing;
  Timer? timer;
  Map get w => widget.w;
  List get sets => w['sets'];
  List<ExerciseSpec> get moves => sessionExercises(w);
  int get index => (w['index'] as int? ?? 0).clamp(0, moves.length - 1).toInt();
  ExerciseSpec get move => moves[index];
  List<Map> get current => [
    for (final e in sets)
      if (e is Map && matchesExercise(e, move)) e,
  ];
  int get restSeconds {
    final value = w['restSeconds'];
    return value is int && const [60, 90, 120, 180].contains(value)
        ? value
        : 90;
  }

  @override
  void initState() {
    super.initState();
    if (moves.isNotEmpty) fill();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void fill() {
    final past = previousFor(widget.history, move);
    final n = current.length;
    final last = n < past.length ? past[n] : n > 0 ? current.last : null;
    kg.text = last?['kg']?.toString() ?? '';
    count.text = last?['count']?.toString() ?? '';
    error = null;
    editing = null;
  }

  @override
  void dispose() {
    timer?.cancel();
    kg.dispose();
    count.dispose();
    super.dispose();
  }

  void startRest([int? seconds]) {
    w['restUntil'] = DateTime.now()
        .add(Duration(seconds: seconds ?? restSeconds))
        .toUtc()
        .toIso8601String();
  }

  void log() {
    final reps = int.tryParse(count.text.trim());
    if (reps == null ||
        reps < 1 ||
        (move.weighted && !validNumber(kg.text, zero: true))) {
      setState(() => error = 'Enter a valid load and positive count.');
      return;
    }
    FocusScope.of(context).unfocus();
    final entry = makeSet(
      move,
      move.weighted ? double.parse(kg.text.trim()) : null,
      reps,
    );
    final prior = editing;
    if (prior != null && sets.contains(prior)) {
      sets[sets.indexOf(prior)] = entry;
    } else {
      sets.add(entry);
      startRest();
      if(widget.preferences['haptics']!=false) HapticFeedback.lightImpact();
    }
    fill();
    widget.save();
  }

  void selectExercise(int target) {
    FocusScope.of(context).unfocus();
    w['index'] = target;
    fill();
    widget.save();
  }

  Future<void> editMoves() async {
    final session = w;
    final original = Routine(widget.slot ?? 1, w['title'], moves);
    final result = await Navigator.of(context).push<Routine>(MaterialPageRoute(
      builder: (_) => RoutineEditor(original, widget.library, logged: sets)));
    if (!mounted || result == null || !identical(session, w)) return;
    final permanent = widget.slot == null ? false : await showDialog<bool>(
      context: context, builder: (ctx) => SimpleDialog(
        title: const Text('Apply workout changes'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, false),
            child: const Text('This session only')),
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, true),
            child: Text('This session and future ${result.title} workouts')),
        ]));
    if (!mounted || permanent == null || !identical(session, w)) return;
    if (!updateMoves(w, result.exercises)) return;
    if (permanent) widget.updateProgramme?.call(result);
    setState(fill);
    widget.save();
  }

  Future<void> finishWorkout() async {
    final keep = sets.isNotEmpty;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(keep ? 'Save ${sets.length} sets to history?' : 'Discard empty workout?'),
        scrollable: true,
        content: keep ? Text(
          "${w['title']} · ${moves.where((e) => setsFor(sets, e).isNotEmpty).length}/${moves.length} exercises logged\n"
          "${clockLabel(elapsedSeconds(w, DateTime.now()) ?? 0)} elapsed\n\n"
          "Only logged sets will be saved. This workout will be marked complete for this week. "
          "Once saved, this session cannot be edited or deleted from history.") : null,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(keep ? 'Save' : 'Discard'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) widget.finish(keep);
  }

  @override
  Widget build(BuildContext context) {
    if (moves.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('This older session has no available exercise list.'),
          action('Finish workout', finishWorkout),
        ],
      );
    }

    final past = previousFor(widget.history, move);
    final best = bestSet(widget.history, move);
    final recordedBest = bestSet([
      ...widget.history,
      {'sets': sets},
    ], move);
    final improved = best != null &&
        recordedBest != null &&
        compareSets(recordedBest, best, move) > 0;
    final i = index;
    final now = DateTime.now();
    final suggestion=widget.preferences['suggest']==false||editing!=null?null:
      progression(widget.history,move,current.length,now);
    final elapsed = elapsedSeconds(w, now);
    final remaining = restRemaining(w, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('${w['title']}  /  ${i + 1} OF ${moves.length}'),
            ),
            if (elapsed != null)
              Text(clockLabel(elapsed), style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerRight, child: TextButton.icon(
          onPressed: editMoves, icon: const Icon(Icons.edit_outlined),
          label: const Text('Edit workout'))),
        DropdownButton<int>(
          value: i,
          isExpanded: true,
          items: [
            for (final (j, exercise) in moves.indexed)
              DropdownMenuItem(
                value: j,
                child: Text('${j + 1}. ${exercise.name}', overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) {
            if (value != null && value != i) selectExercise(value);
          },
        ),
        gap,
        display(move.name, 40),
        const SizedBox(height: 8),
        if (past.isNotEmpty)
          Text('LAST · ${past.map(exerciseSummary).join('  /  ')}'),
        if(suggestion!=null)
          ApexDisclosure('Set ${current.length+1} suggestion',[
            Text(suggestion.text),
            const Text('Skip if painful or form breaks down.'),
            if(suggestion.count!=null) TextButton(onPressed:(){
              kg.text=suggestion.kg??'';
              count.text=suggestion.count.toString();
            },child:const Text('Fill suggested set')),
          ]),
        if (best != null)
          Text('BEST · ${exerciseSummary(best)}'),
        if (improved)
          const Text(
            'NEW LOGGED BEST',
            style: TextStyle(color: flame, fontWeight: FontWeight.bold),
          ),
        const Divider(),
        for (final (j, e) in current.indexed)
          Row(
            children: [
              Expanded(
                child: TweenAnimationBuilder<double>(
                  key:ObjectKey(e),tween:Tween(begin:0.0,end:1.0),
                  duration:widget.preferences['motion']==false||MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:200),
                  builder:(_,value,child)=>Opacity(opacity:value,child:child),
                  child:Text('SET ${j + 1}   ${exerciseSummary(e)}')),
              ),
              IconButton(
                tooltip: 'Edit set',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => setState(() {
                  editing = e;
                  kg.text = e['kg']?.toString() ?? '';
                  count.text = e['count']?.toString() ?? '';
                  error = null;
                }),
              ),
              IconButton(
                tooltip: 'Remove set',
                icon: const Icon(Icons.undo),
                onPressed: () {
                  sets.remove(e);
                  fill();
                  widget.save();
                },
              ),
            ],
          ),
        Row(
          children: [
            if (move.weighted)
              Expanded(
                child: TextField(
                  controller: kg,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: move.unit),
                ),
              ),
            if (move.weighted) const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: count,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: move.unit == 'Seconds' ? 'Seconds' : 'Reps',
                ),
              ),
            ),
          ],
        ),
        if (error != null)
          Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        gap,
        action(editing == null ? 'Complete set' : 'Save set', log),
        if(editing==null&&current.isNotEmpty)
          TextButton.icon(icon:const Icon(Icons.repeat),label:const Text('Repeat last set'),onPressed:(){
            final last=current.last;
            kg.text=last['kg']?.toString()??'';
            count.text=last['count'].toString();
            log();
          }),
        if (editing != null)
          TextButton(onPressed: () => setState(fill), child: const Text('Cancel edit')),
        gap,
        const Divider(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('REST TIMER'),
                  display(remaining == 0 ? 'Ready' : clockLabel(remaining), 32),
                ],
              ),
            ),
            DropdownButton<int>(
              value: restSeconds,
              items: [
                for (final seconds in const [60, 90, 120, 180])
                  DropdownMenuItem(value: seconds, child: Text('$seconds s')),
              ],
              onChanged: (value) {
                if (value == null) return;
                w['restSeconds'] = value;
                widget.save();
              },
            ),
          ],
        ),
        Row(
          children: [
            if (remaining > 0) ...[
              TextButton(
                onPressed: () {
                  startRest(remaining + 30);
                  widget.save();
                },
                child: const Text('+30 sec'),
              ),
              TextButton(
                onPressed: () {
                  w.remove('restUntil');
                  widget.save();
                },
                child: const Text('Skip rest'),
              ),
            ] else
              TextButton(
                onPressed: () {
                  startRest();
                  widget.save();
                },
                child: const Text('Start rest'),
              ),
          ],
        ),
        const Divider(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final dir in [-1, 1])
              TextButton(
                onPressed: i + dir < 0 || i + dir >= moves.length
                    ? null
                    : () => selectExercise(i + dir),
                child: Text(dir < 0 ? 'Previous' : 'Next exercise'),
              ),
          ],
        ),
        gap,
        OutlinedButton(
          onPressed: finishWorkout,
          child: Text(sets.isEmpty ? 'Discard empty workout' : 'Finish workout'),
        ),
      ],
    );
  }
}

class TrainingHistory extends StatefulWidget {
  final List history;
  final VoidCallback save;
  const TrainingHistory(this.history, this.save, {super.key});

  @override
  State<TrainingHistory> createState() => _TrainingHistoryState();
}

class _TrainingHistoryState extends State<TrainingHistory> {
  String? selectedKey;

  @override
  Widget build(BuildContext context) {
    final exercises = <String, ExerciseSpec>{};
    for (final workout in widget.history) {
      if (workout is! Map || workout['sets'] is! List) continue;
      for (final set in workout['sets']) {
        if (set is! Map) continue;
        final exercise = ExerciseSpec(set['name'].toString(), setUnit(set));
        exercises[exercise.key] = exercise;
      }
    }
    final choices = exercises.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final selected = exercises[selectedKey] ?? (choices.isEmpty ? null : choices.first);
    final best = selected == null ? null : bestSet(widget.history, selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        display('History'),
        gap,
        if (widget.history.isEmpty)
          const Text('Your completed workouts will appear here.'),
        for (final workout in widget.history.reversed)
          if (workout is Map && workout['sets'] is List)
            ExpansionTile(
              title: Text(workout['title'].toString()),
              subtitle: Text(
                "${workout['date']} · ${(workout['sets'] as List).length} sets"
                "${workout['durationSeconds'] is int ? ' · ${clockLabel(workout['durationSeconds'])}' : ''}",
              ),
              children: [
                ListTile(
                  title: const Text('Logged load volume'),
                  subtitle: Text('${numberLabel(loggedVolume(workout['sets']))} kg·reps'),
                ),
                for (final entry in (workout['sets'] as List))
                  if (entry is Map)
                    ListTile(
                      title: Text(entry['name'].toString()),
                      subtitle: Text(exerciseSummary(entry)),
                    ),
              ],
            ),
        if (selected != null) ...[
          gap,
          const Divider(),
          display('Exercise progress', 30),
          DropdownButton<String>(
            isExpanded: true,
            value: selected.key,
            items: [
              for (final exercise in choices)
                DropdownMenuItem(
                  value: exercise.key,
                  child: Text(
                    '${exercise.name} · ${exercise.unit}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => setState(() => selectedKey = value),
          ),
          if (best != null) ...[
            const Text('BEST LOGGED SET'),
            display(exerciseSummary(best), 26),
            if (selected.unit == 'Assistance (kg)')
              const Text('Lowest assistance, then highest reps at that assistance.'),
          ],
          const SizedBox(height: 12),
          const Text('RECENT SESSIONS'),
          for (final workout in widget.history.reversed
              .where((w) => w is Map && w['sets'] is List &&
                  setsFor(w['sets'], selected).isNotEmpty).take(6))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(workout['date'].toString()),
              subtitle: Text(setsFor(workout['sets'], selected).map(exerciseSummary).join('  /  ')),
            ),
          const Text(
            'Load volume uses logged kg × reps; per-hand values are not doubled. Assisted, timed and bodyweight sets are excluded.',
          ),
        ],
      ],
    );
  }
}
