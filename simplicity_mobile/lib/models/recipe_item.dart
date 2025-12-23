import 'package:simplicity_mobile/gen/assets.gen.dart';

class RecipeItem {
  final String name;
  final String category;
  final AssetGenImage image;
  final String calories;
  final String protein;
  final String carbs;
  final String fat;
  final List<String> ingredients;

  const RecipeItem({
    required this.name,
    required this.category,
    required this.image,
    this.calories = '320kcal',
    this.protein = '42g',
    this.carbs = '24g',
    this.fat = '9g',
    this.ingredients = const [
      '1 slice whole-grain bread',
      '1/2 ripe avocado',
      '1 egg',
      'Salt & pepper to taste',
    ],
  });
}
