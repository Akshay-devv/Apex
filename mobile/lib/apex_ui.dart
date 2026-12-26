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
