/// Offline nutrition diary. Reference values are estimates; logged entries
/// snapshot their food's values so library changes never rewrite history.
const mealNames = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];
const nutrientKeys = ['energy', 'protein', 'carbs', 'fat', 'water'];

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
String quantity(num n) => !n.isFinite ? '—' : n == n.roundToDouble()
    ? n.toStringAsFixed(0)
    : n.toStringAsFixed(1);
double? readAmount(String? input, {bool zero = false}) {
  final n = double.tryParse(input?.trim() ?? '');
  return n != null && n.isFinite && (zero && n == 0 || n >= 0.1) && n <= 1000000
      ? n : null;
}

class Nutrition {
  final double energy, protein, carbs, fat;
  const Nutrition(this.energy, this.protein, this.carbs, this.fat);
  const Nutrition.zero() : this(0, 0, 0, 0);
  Nutrition operator +(Nutrition other) => Nutrition(
    energy + other.energy, protein + other.protein,
    carbs + other.carbs, fat + other.fat,
  );
  Nutrition scale(double n) =>
      Nutrition(energy * n, protein * n, carbs * n, fat * n);
  Map<String, dynamic> toJson() => {
    'energy': energy, 'protein': protein, 'carbs': carbs, 'fat': fat,
  };
  factory Nutrition.fromJson(Map m) => Nutrition(
    (m['energy'] as num).toDouble(), (m['protein'] as num).toDouble(),
    (m['carbs'] as num).toDouble(), (m['fat'] as num).toDouble(),
  );
}

class Food {
  final String name, unit, source;
  final double basis;
  final Nutrition nutrients;
  const Food(this.name, this.basis, this.unit, this.nutrients, this.source);
  Nutrition forAmount(double amount) => nutrients.scale(amount / basis);
  Map<String, dynamic> toJson() => {
    'name': name, 'basis': basis, 'unit': unit,
    'nutrients': nutrients.toJson(), 'source': source,
  };
  factory Food.fromJson(Map m) => Food(
    m['name'] as String, (m['basis'] as num).toDouble(),
    m['unit'] as String, Nutrition.fromJson(m['nutrients'] as Map),
    m['source'] as String,
  );
}

// USDA Table 9 (Energy and macronutrients, Release 13; rounded household
// portions); FSANZ AFCD F009147 (total carb approximated as available + fibre),
// F003705 (egg white). Sources and limitations in README.
const usda = 'USDA reference';
const afcd = 'FSANZ reference';
const starterFoods = <Food>[
  Food('Egg, whole, boiled', 50, 'g', Nutrition(78, 6, 1, 5), usda),
  Food('Egg white, raw', 100, 'g', Nutrition(49, 11.6, 0.4, 0), afcd),
  Food('Chickpeas (chana), cooked', 164, 'g', Nutrition(269, 15, 45, 4), usda),
  Food('Lentils (dal), cooked, plain', 198, 'g', Nutrition(230, 18, 40, 1), usda),
  Food('Soy granules, dry', 100, 'g', Nutrition(320, 51.5, 32.7, 1.2), afcd),
  Food('Peanuts, dry roasted', 28, 'g', Nutrition(166, 7, 6, 14), usda),
  Food('Banana, edible portion', 118, 'g', Nutrition(109, 1, 28, 1), usda),
  Food('Milk, whole', 244, 'g', Nutrition(150, 8, 11, 8), usda),
  Food('Yoghurt (curd), plain, whole milk', 227, 'g', Nutrition(139, 8, 11, 7), usda),
  Food('Rice, white, cooked', 158, 'g', Nutrition(205, 4, 45, 0), usda),
  Food('Oats, cooked in water', 234, 'g', Nutrition(145, 6, 25, 2), usda),
];

class FoodEntry {
  final Food food;
  final double amount;
  final String meal;
  const FoodEntry(this.food, this.amount, this.meal);
  Nutrition get nutrition => food.forAmount(amount);
  Map<String, dynamic> toJson() =>
      {'food': food.toJson(), 'amount': amount, 'meal': meal};
  factory FoodEntry.fromJson(Map m) => FoodEntry(
    Food.fromJson(m['food'] as Map), (m['amount'] as num).toDouble(),
    m['meal'] as String,
  );
  FoodEntry inMeal(String value) => FoodEntry(food, amount, value);
}

class FuelDay {
  final List<FoodEntry> entries;
  final List<double> water;
  const FuelDay(this.entries, this.water);
  factory FuelDay.fromJson(Map? m) => FuelDay(
    [for (final e in (m?['entries'] as List? ?? [])) FoodEntry.fromJson(e as Map)],
    [for (final w in (m?['water'] as List? ?? [])) (w as num).toDouble()],
  );
  Nutrition get total =>
      entries.fold(const Nutrition.zero(), (n, e) => n + e.nutrition);
  double get waterTotal => water.fold(0.0, (a, b) => a + b);
  Map<String, dynamic> toJson() => {
    'entries': entries.map((e) => e.toJson()).toList(),
    'water': water.toList(),
  };
}

class SavedMeal {
  final String name;
  final List<FoodEntry> entries;
  SavedMeal(this.name, Iterable<FoodEntry> entries)
      : entries = List.unmodifiable(entries);
  factory SavedMeal.fromJson(Map m) => SavedMeal(m['name'] as String,
    (m['entries'] as List).map((e) => FoodEntry.fromJson(e as Map)));
  Map<String, dynamic> toJson() => {
    'name': name, 'entries': entries.map((e) => e.toJson()).toList(),
  };
}

class FuelStore {
  final Map<String, dynamic> data;
  const FuelStore(this.data);
  Map<String, dynamic>? get _read => data['fuel'] as Map<String, dynamic>?;
  Map<String, dynamic> get _write =>
      (data['fuel'] ??= <String, dynamic>{}) as Map<String, dynamic>;
  FuelDay day(DateTime date) =>
      FuelDay.fromJson((_read?['days'] as Map?)?[dayKey(date)] as Map?);
  void _putDay(DateTime date, FuelDay day) {
    final days = (_write['days'] ??= <String, dynamic>{}) as Map;
    if (day.entries.isEmpty && day.water.isEmpty) {
      days.remove(dayKey(date));
    } else {
      days[dayKey(date)] = day.toJson();
    }
  }
  void addEntry(DateTime date, FoodEntry entry) {
    final log = day(date);
    log.entries.add(entry);
    _putDay(date, log);
  }
  void editEntry(DateTime date, int index, FoodEntry entry) {
    final log = day(date);
    log.entries[index] = entry;
    _putDay(date, log);
  }
  void removeEntry(DateTime date, int index) {
    final log = day(date);
    log.entries.removeAt(index);
    _putDay(date, log);
  }
  void addWater(DateTime date, double ml) {
    final log = day(date);
    log.water.add(ml);
    _putDay(date, log);
  }
  void undoWater(DateTime date) {
    final log = day(date);
    if (log.water.isEmpty) return;
    log.water.removeLast();
    _putDay(date, log);
  }
  List<Food> get customFoods => [
    for (final f in (_read?['foods'] as List? ?? [])) Food.fromJson(f as Map),
  ];
  List<Food> get library => [...customFoods, ...starterFoods];
  void saveFood(Food food) {
    final foods = customFoods
      ..removeWhere((f) => f.name.toLowerCase() == food.name.toLowerCase())
      ..add(food);
    _write['foods'] = foods.map((f) => f.toJson()).toList();
  }
  void removeFood(Food food) {
    final foods = customFoods..removeWhere((f) => f.name == food.name);
    _write['foods'] = foods.map((f) => f.toJson()).toList();
  }
  List<SavedMeal> get savedMeals => [
    for (final m in (_read?['meals'] as List? ?? [])) SavedMeal.fromJson(m as Map),
  ];
  void saveMeal(SavedMeal meal) {
    final meals = savedMeals..add(meal);
    _write['meals'] = meals.map((m) => m.toJson()).toList();
  }
  void removeMeal(int index) {
    final meals = savedMeals..removeAt(index);
    _write['meals'] = meals.map((m) => m.toJson()).toList();
  }
  void logMeal(DateTime date, SavedMeal meal, String category) {
    final log = day(date);
    log.entries.addAll(meal.entries.map((e) => e.inMeal(category)));
    _putDay(date, log);
  }
  Map<String, double> get targets => {
    for (final e in (_read?['targets'] as Map? ?? {}).entries)
      if (e.key is String && e.value is num) e.key as String: (e.value as num).toDouble(),
  };
  void setTargets(Map<String, double> values) => _write['targets'] = values;
}
