import 'package:material_ui/material_ui.dart';
import 'apex_ui.dart';
import 'fuel.dart';

class FuelPage extends StatefulWidget {
  final FuelStore store;
  final VoidCallback save;
  const FuelPage(this.store, this.save, {super.key});
  @override
  State<FuelPage> createState() => _FuelPageState();
}

class _FuelPageState extends State<FuelPage> {
  DateTime date = dayOnly(DateTime.now());
  FuelStore get store => widget.store;
  void changed() {
    setState(() {});
    widget.save();
  }

  Future<void> addFood(String meal) async {
    final selected = await Navigator.of(context).push<Food>(
      MaterialPageRoute(builder: (_) => FoodPicker(store, changed)),
    );
    if (!mounted || selected == null) return;
    final entry = await Navigator.of(context).push<FoodEntry>(
      MaterialPageRoute(builder: (_) => PortionPage(selected, meal)),
    );
    if (!mounted || entry == null) return;
    store.addEntry(date, entry);
    changed();
  }

  Future<void> editFood(int index, FoodEntry entry) async {
    final edited = await Navigator.of(context).push<FoodEntry>(
      MaterialPageRoute(builder: (_) => PortionPage(
        entry.food, entry.meal, existing: entry,
      )),
    );
    if (!mounted || edited == null) return;
    store.editEntry(date, index, edited);
    changed();
  }

  Future<void> copyMeal(String meal) async {
    final source=await showDatePicker(context:context,firstDate:DateTime(1900),
      lastDate:DateTime(date.year,date.month,date.day-1),
      initialDate:DateTime(date.year,date.month,date.day-1));
    if(!mounted||source==null)return;
    final items=store.day(source).entries.where((e)=>e.meal==meal).toList();
    if(items.isEmpty){
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('No $meal logged that day.')));
      return;
    }
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(scrollable:true,
      title:Text('Copy $meal?'),content:Text(items.map((e)=>'${e.food.name} · ${quantity(e.amount)} ${e.food.unit}').join('\n')),
      actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Log again'))]));
    if(!mounted||ok!=true)return;
    final target=date;
    final start=store.day(target).entries.length;
    for(final e in items){store.addEntry(target,e);}
    changed();
    final snapshot=store.day(target).entries.map((e)=>e.toJson()).toString();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$meal copied. Tap any item to edit.'),
      action:SnackBarAction(label:'Undo',onPressed:(){
        if(!mounted||snapshot!=store.day(target).entries.map((e)=>e.toJson()).toString())return;
        for(int i=0;i<items.length;i++){store.removeEntry(target,start);}
        changed();
      })));
  }

  Future<void> addWater() async {
    final amount = await showDialog<double>(
      context: context,
      builder: (_) => const WaterDialog(),
    );
    if (!mounted || amount == null) return;
    store.addWater(date, amount);
    changed();
  }

  Future<void> saveMeal(String category, List<FoodEntry> entries) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => MealNameDialog(category),
    );
    if (!mounted || name == null) return;
    store.saveMeal(SavedMeal(name, entries));
    changed();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved "$name" for reuse.')),
    );
  }

  Future<void> reuseMeal(String category) async {
    final meal = await Navigator.of(context).push<SavedMeal>(
      MaterialPageRoute(builder: (_) => SavedMealsPage(store, changed)),
    );
    if (!mounted || meal == null) return;
    store.logMeal(date, meal, category);
    changed();
  }

  Future<void> editTargets() async {
    final targets = await Navigator.of(context).push<Map<String, double>>(
      MaterialPageRoute(builder: (_) => TargetsPage(store.targets)),
    );
    if (!mounted || targets == null) return;
    store.setTargets(targets);
    changed();
  }

  @override
  Widget build(BuildContext context) {
    final log = store.day(date);
    final today = dayOnly(DateTime.now());
    final targets = store.targets;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: display('Fuel', 54)),
          TextButton(onPressed: editTargets, child: const Text('Targets')),
        ]),
        const Divider(),
        Row(children: [
          IconButton(
            tooltip: 'Previous day',
            onPressed: () => setState(() => date = DateTime(date.year, date.month, date.day - 1)),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(child: TextButton(
            onPressed: () async {
              final selected = await showDatePicker(
                context: context, initialDate: date,
                firstDate: DateTime(1900), lastDate: today,
              );
              if (mounted && selected != null) setState(() => date = selected);
            },
            child: Text(date == today ? 'TODAY' :
              MaterialLocalizations.of(context).formatMediumDate(date).toUpperCase()),
          )),
          IconButton(
            tooltip: 'Next day',
            onPressed: date.isBefore(today)
                ? () => setState(() => date = DateTime(date.year, date.month, date.day + 1))
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ]),
        const Divider(),
        FuelTotals(log, targets),
        const SizedBox(height: 18),
        action('Log food', () => addFood('Breakfast')),
        const SizedBox(height: 18),
        const Divider(),
        Row(children: [
          const Icon(Icons.water_drop_outlined, size: 22),
          const SizedBox(width: 8),
          Expanded(child: display('Water', 27)),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown,
            child: display('${quantity(log.waterTotal)} mL', 28))),
        ]),
        if (targets['water'] != null) ...[
          Text('of ${quantity(targets['water']!)} mL'),
          ApexTargetBar(log.waterTotal, targets['water']!, 'Water target'),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final ml in [250.0, 500.0])
            OutlinedButton(
              onPressed: () { store.addWater(date, ml); changed(); },
              child: Text('+${quantity(ml)} mL'),
            ),
          OutlinedButton(onPressed: addWater, child: const Text('Custom')),
          if (log.water.isNotEmpty)
            IconButton(tooltip: 'Undo water', icon: const Icon(Icons.undo),
              onPressed: () { store.undoWater(date); changed(); }),
        ]),
        const SizedBox(height: 16),
        const Divider(),
        Row(children: [
          Expanded(child: display('Meals', 30)),
          Text('${log.entries.length} items'),
        ]),
        for (final meal in mealNames) ...[
          const Divider(),
          ApexDisclosure(
            meal,
            [
              for (var i = 0; i < log.entries.length; i++)
                if (log.entries[i].meal == meal)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(log.entries[i].food.name),
                    subtitle: Text('${quantity(log.entries[i].amount)} ${log.entries[i].food.unit}'
                        '  •  ${quantity(log.entries[i].nutrition.energy)} kcal'),
                    onTap: () => editFood(i, log.entries[i]),
                    trailing: IconButton(tooltip: 'Delete ${log.entries[i].food.name}',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final confirmed = await confirmDelete(context, log.entries[i].food.name);
                        if (!mounted || !confirmed) return;
                        store.removeEntry(date, i);
                        changed();
                      }),
                  ),
              Wrap(spacing: 6, runSpacing: 4, children: [
                OutlinedButton(onPressed: () => addFood(meal), child: Text('Add to $meal')),
                if (log.entries.any((e) => e.meal == meal))
                  TextButton(onPressed: () => saveMeal(meal, log.entries.where((e) => e.meal == meal).toList()),
                    child: const Text('Save as meal')),
                if(date.isAfter(DateTime(1900))) TextButton(onPressed:()=>copyMeal(meal),child:const Text('Copy from date')),
                if (store.savedMeals.isNotEmpty)
                  TextButton(onPressed: () => reuseMeal(meal), child: const Text('Use saved meal')),
              ]),
            ],
            key: PageStorageKey('meal-${dayKey(date)}-$meal'),
            subtitle: mealSummary(log, meal),
          ),
        ],
        const Divider(),
        const Padding(padding: EdgeInsets.only(top: 8),
          child: Text('Nutrition values are estimates. Check labels or recipes when logging.')),
      ],
    );
  }
}

String mealSummary(FuelDay log, String meal) {
  final entries = log.entries.where((entry) => entry.meal == meal);
  final total = entries.fold(const Nutrition.zero(), (sum, item) => sum + item.nutrition);
  if (entries.isEmpty) return 'No food logged';
  return '${quantity(total.energy)} kcal  •  ${entries.length} ${entries.length == 1 ? 'item' : 'items'}';
}

class FuelTotals extends StatelessWidget {
  final FuelDay log;
  final Map<String, double> targets;
  const FuelTotals(this.log, this.targets, {super.key});
  @override
  Widget build(BuildContext context) {
    final n = log.total;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('ENERGY LOGGED'),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
        child: display('${quantity(n.energy)} kcal', 48)),
      if (targets['energy'] != null) ...[
        Text('of ${quantity(targets['energy']!)} kcal'),
        ApexTargetBar(n.energy, targets['energy']!, 'Energy target'),
      ],
      const SizedBox(height: 14),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (name, key, value) in [
          ('PROTEIN', 'protein', n.protein),
          ('CARBS', 'carbs', n.carbs),
          ('FAT', 'fat', n.fat),
        ])
          Expanded(child: Padding(padding: const EdgeInsets.only(right: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(name)),
              FittedBox(fit: BoxFit.scaleDown, child: display('${quantity(value)} g', 28)),
              if (targets[key] != null) ...[
                Text('of ${quantity(targets[key]!)} g'),
                ApexTargetBar(value, targets[key]!, '$name target'),
              ],
            ]))),
      ]),
    ]);
  }
}

Future<bool> confirmDelete(BuildContext context, String name) async =>
    await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Delete entry?'),
      content: Text(name),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
      ],
    )) ?? false;

class FoodPicker extends StatefulWidget {
  final FuelStore store;
  final VoidCallback save;
  const FoodPicker(this.store, this.save, {super.key});
  @override
  State<FoodPicker> createState() => _FoodPickerState();
}
class _FoodPickerState extends State<FoodPicker> {
  String query = '';
  Future<void> custom() async {
    final food = await Navigator.of(context).push<Food>(
      MaterialPageRoute(builder: (_) => CustomFoodPage(initialName: query.trim())),
    );
    if (!mounted || food == null) return;
    widget.store.saveFood(food);
    widget.save();
    Navigator.pop(context, food);
  }
  @override
  Widget build(BuildContext context) {
    final recent=<String,Food>{};
    final now=DateTime.now();
    for(int i=0;i<14;i++){
      for(final e in widget.store.day(DateTime(now.year,now.month,now.day-i)).entries.reversed){
        recent.putIfAbsent(e.food.name,()=>e.food);
      }
    }
    final foods = widget.store.library.where((f) =>
      f.name.toLowerCase().contains(query.trim().toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: display('Food library', 25)),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        TextField(
          key: const ValueKey('food-search'),
          onChanged: (s) => setState(() => query = s),
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Search foods'),
        ),
        gap,
        if(query.isEmpty&&recent.isNotEmpty)...[
          const ApexSectionLabel('Recently logged'),
          Wrap(spacing:6,children:[for(final food in recent.values.take(5))
            ActionChip(label:Text(food.name),onPressed:()=>Navigator.pop(context,food))]),
          gap,
        ],
        action('Create custom food', custom),
        const SizedBox(height: 12),
        if (foods.isEmpty) const Text('No matches. Create a food using your label or recipe.'),
        for (final food in foods) ...[
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(food.name),
            subtitle: Text('${quantity(food.nutrients.energy)} kcal / ${quantity(food.basis)} ${food.unit}  •  ${food.source}'),
            trailing: food.source == 'Custom'
                ? IconButton(tooltip: 'Remove custom food', icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (!await confirmDelete(context, food.name) || !mounted) return;
                      widget.store.removeFood(food);
                      widget.save();
                      setState(() {});
                    })
                : const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, food),
          ),
        ],
      ])),
    );
  }
}

class PortionPage extends StatefulWidget {
  final Food food;
  final String meal;
  final FoodEntry? existing;
  const PortionPage(this.food, this.meal, {this.existing, super.key});
  @override
  State<PortionPage> createState() => _PortionPageState();
}
class _PortionPageState extends State<PortionPage> {
  final form = GlobalKey<FormState>();
  late String amount = (widget.existing?.amount ?? widget.food.basis).toString();
  late String meal = widget.meal;
  @override
  Widget build(BuildContext context) {
    final food = widget.food;
    final n = food.forAmount(readAmount(amount) ?? 0);
    return Scaffold(
      appBar: AppBar(title: display(widget.existing == null ? 'Log portion' : 'Edit entry', 25)),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        display(food.name, 30),
        Text('${food.source} • per ${quantity(food.basis)} ${food.unit}'),
        gap,
        Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(
            key: const ValueKey('portion-amount'),
            initialValue: amount,
            onChanged: (s) => setState(() => amount = s),
            decoration: InputDecoration(labelText: 'Amount (${food.unit})'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (s) => readAmount(s) == null ? 'Enter a positive amount' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: meal, decoration: const InputDecoration(labelText: 'Meal'),
            items: [for (final m in mealNames) DropdownMenuItem(value: m, child: Text(m))],
            onChanged: (s) => setState(() => meal = s!),
          ),
          gap,
          display('${quantity(n.energy)} kcal', 44),
          Text('Protein ${quantity(n.protein)} g  •  Carbs ${quantity(n.carbs)} g  •  Fat ${quantity(n.fat)} g'),
          gap,
          action(widget.existing == null ? 'Add to diary' : 'Save entry', () {
            if (!form.currentState!.validate()) return;
            Navigator.pop(context, FoodEntry(food, readAmount(amount)!, meal));
          }),
        ])),
      ])),
    );
  }
}

class CustomFoodPage extends StatefulWidget {
  final String initialName;
  const CustomFoodPage({this.initialName = '', super.key});
  @override
  State<CustomFoodPage> createState() => _CustomFoodPageState();
}
class _CustomFoodPageState extends State<CustomFoodPage> {
  final form = GlobalKey<FormState>();
  late String name = widget.initialName;
  String unit = 'g';
  String basis = '100';
  final values = <String, double>{};
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: display('Custom food', 25)),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Enter nutrition values for the same reference amount using your package or recipe.'),
      gap,
      Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(initialValue: name, decoration: const InputDecoration(labelText: 'Food name'),
          validator: (s) => s == null || s.trim().isEmpty ? 'Enter a food name' : null,
          onSaved: (s) => name = s!.trim()),
        DropdownButtonFormField<String>(
          initialValue: unit, decoration: const InputDecoration(labelText: 'Unit'),
          items: [for (final u in ['g', 'mL', 'serving']) DropdownMenuItem(value: u, child: Text(u))],
          onChanged: (s) => setState(() => unit = s!),
        ),
        TextFormField(initialValue: basis, decoration: InputDecoration(labelText: 'Reference amount ($unit)'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: (s) => readAmount(s) == null ? 'Enter a positive amount' : null,
          onSaved: (s) => basis = s!),
        for (final (key, label) in nutrientFields)
          TextFormField(
            key: ValueKey('custom-$key'), decoration: InputDecoration(labelText: label),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (s) => readAmount(s, zero: true) == null ? 'Enter a valid value (zero allowed)' : null,
            onSaved: (s) => values[key] = readAmount(s, zero: true)!,
          ),
        gap,
        const Text('If a label or recipe does not provide a value, look it up before saving.'),
        gap,
        action('Save food', () {
          final state = form.currentState!;
          if (!state.validate()) return;
          state.save();
          Navigator.pop(context, Food(name, readAmount(basis)!, unit,
            Nutrition(values['energy']!, values['protein']!, values['carbs']!, values['fat']!), 'Custom'));
        }),
      ])),
    ])),
  );
}

const nutrientFields = [
  ('energy', 'Energy (kcal)'), ('protein', 'Protein (g)'),
  ('carbs', 'Carbohydrates (g)'), ('fat', 'Fat (g)'),
];

class TargetsPage extends StatefulWidget {
  final Map<String, double> targets;
  const TargetsPage(this.targets, {super.key});
  @override
  State<TargetsPage> createState() => _TargetsPageState();
}
class _TargetsPageState extends State<TargetsPage> {
  final form = GlobalKey<FormState>();
  final values = <String, double>{};
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: display('Daily targets', 25)),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Targets are optional and user-defined. Leave any field blank to track without a target.'),
      gap,
      Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (key, label) in [...nutrientFields, ('water', 'Water (mL)')])
          TextFormField(
            initialValue: widget.targets[key]?.toString(),
            decoration: InputDecoration(labelText: label),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (s) => s == null || s.trim().isEmpty || readAmount(s) != null
                ? null : 'Enter a positive number or leave blank',
            onSaved: (s) {
              final value = readAmount(s);
              if (value != null) values[key] = value;
            },
          ),
        gap,
        action('Save targets', () {
          if (!form.currentState!.validate()) return;
          values.clear();
          form.currentState!.save();
          Navigator.pop(context, values);
        }),
      ])),
    ])),
  );
}

class WaterDialog extends StatefulWidget {
  const WaterDialog({super.key});
  @override
  State<WaterDialog> createState() => _WaterDialogState();
}
class _WaterDialogState extends State<WaterDialog> {
  final form = GlobalKey<FormState>();
  String amount = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Log water'),
    content: Form(key: form, child: TextFormField(
      autofocus: true, onChanged: (s) => amount = s,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(labelText: 'Amount (mL)'),
      validator: (s) => readAmount(s) == null ? 'Enter a positive amount' : null,
    )),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: () {
        if (form.currentState!.validate()) Navigator.pop(context, readAmount(amount));
      }, child: const Text('Add')),
    ],
  );
}

class MealNameDialog extends StatefulWidget {
  final String initialName;
  const MealNameDialog(this.initialName, {super.key});
  @override
  State<MealNameDialog> createState() => _MealNameDialogState();
}
class _MealNameDialogState extends State<MealNameDialog> {
  final form = GlobalKey<FormState>();
  late String name = widget.initialName;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Save meal'),
    content: Form(key: form, child: TextFormField(
      initialValue: name, onChanged: (s) => name = s,
      decoration: const InputDecoration(labelText: 'Meal name'),
      validator: (s) => s == null || s.trim().isEmpty ? 'Enter a name' : null,
    )),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: () {
        if (form.currentState!.validate()) Navigator.pop(context, name.trim());
      }, child: const Text('Save')),
    ],
  );
}

class SavedMealsPage extends StatefulWidget {
  final FuelStore store;
  final VoidCallback save;
  const SavedMealsPage(this.store, this.save, {super.key});
  @override
  State<SavedMealsPage> createState() => _SavedMealsPageState();
}
class _SavedMealsPageState extends State<SavedMealsPage> {
  @override
  Widget build(BuildContext context) {
    final meals = widget.store.savedMeals;
    return Scaffold(
      appBar: AppBar(title: display('Saved meals', 25)),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        if (meals.isEmpty) const Text('No saved meals yet. Save a meal from your diary.'),
        for (var i = 0; i < meals.length; i++) ...[
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(meals[i].name),
            subtitle: Text('${meals[i].entries.length} foods • ${quantity(meals[i].entries.fold(
              const Nutrition.zero(), (a, b) => a + b.nutrition).energy)} kcal'),
            onTap: () => Navigator.pop(context, meals[i]),
            trailing: IconButton(tooltip: 'Delete saved meal',
              icon: const Icon(Icons.delete_outline), onPressed: () async {
                if (!await confirmDelete(context, meals[i].name) || !mounted) return;
                widget.store.removeMeal(i);
                widget.save();
                setState(() {});
              }),
          ),
        ],
      ])),
    );
  }
}
