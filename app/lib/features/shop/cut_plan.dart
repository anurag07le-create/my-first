/// The cutting calculator: how many pieces a length of cloth yields, split
/// evenly across the four sizes M / L / XL / XXL.
class CutPlan {
  final int total;
  final List<int> sizes; // [M, L, XL, XXL]
  final num used;
  final num left;
  const CutPlan(this.total, this.sizes, this.used, this.left);
}

CutPlan cutPlan(num balance, num perPiece, {num? useMetres}) {
  num b = balance;
  if (useMetres != null && useMetres < b) b = useMetres < 0 ? 0 : useMetres;
  if (perPiece <= 0) return const CutPlan(0, [0, 0, 0, 0], 0, 0);
  final total = (b / perPiece + 1e-9).floor();
  final per = total ~/ 4;
  final x = total % 4;
  final sizes = [for (var i = 0; i < 4; i++) per + (i < x ? 1 : 0)];
  final used = ((total * perPiece) * 100).round() / 100;
  final left = ((balance - used) * 100).round() / 100;
  return CutPlan(total, sizes, used, left);
}

const kSizeLabels = ['M', 'L', 'XL', 'XXL'];

/// "85 86 44.25 73.5" or "85,86" -> [85, 86, 44.25, 73.5]
List<num> parseRolls(String s) {
  final matches = RegExp(r'\d+(\.\d+)?').allMatches(s);
  return matches.map((m) => num.parse(m.group(0)!)).toList();
}
