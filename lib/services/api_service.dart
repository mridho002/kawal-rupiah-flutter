import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_generative_ai/google_generative_ai.dart';

class APIService {
  static final APIService _instance = APIService._internal();
  factory APIService() => _instance;
  APIService._internal();

  // Fetch recipe info from MealDB API
  Future<Map<String, dynamic>?> fetchRecipeFromMealDB(String foodName) async {
    try {
      // 1. Try to search by full name
      final url = Uri.parse("https://www.themealdb.com/api/json/v1/1/search.php?s=${Uri.encodeComponent(foodName)}");
      final response = await http.get(url);
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List? meals = data['meals'];
        if (meals != null && meals.isNotEmpty) {
          return _parseMeal(meals.first);
        }
      }
      
      // 2. If not found, try to search by the first word of the name (e.g., "mango" from "mango sticky rice")
      final words = foodName.split(' ');
      if (words.isNotEmpty && words[0].toLowerCase() != 'nasi' && words[0].toLowerCase() != 'ayam') {
        final fallbackUrl = Uri.parse("https://www.themealdb.com/api/json/v1/1/search.php?s=${Uri.encodeComponent(words[0])}");
        final fallbackResponse = await http.get(fallbackUrl);
        if (fallbackResponse.statusCode == 200) {
          final data = json.decode(fallbackResponse.body);
          final List? meals = data['meals'];
          if (meals != null && meals.isNotEmpty) {
            return _parseMeal(meals.first);
          }
        }
      }
    } catch (e) {
      print("APIService: MealDB fetch failed: $e");
    }
    return null;
  }

  Map<String, dynamic> _parseMeal(Map<String, dynamic> meal) {
    List<String> ingredients = [];
    for (int i = 1; i <= 20; i++) {
      final ingredient = meal['strIngredient$i'];
      final measure = meal['strMeasure$i'];
      if (ingredient != null && ingredient.toString().trim().isNotEmpty) {
        ingredients.add("${ingredient.toString().trim()} (${measure?.toString().trim() ?? ''})");
      }
    }

    return {
      'name': meal['strMeal'] ?? 'Unknown',
      'thumbnail': meal['strMealThumb'] ?? '',
      'instructions': meal['strInstructions'] ?? 'No instructions available.',
      'ingredients': ingredients,
    };
  }

  // Fetch nutrition details from Gemini API
  Future<Map<String, String>> fetchNutritionFromGemini(String foodName, String apiKey) async {
    try {
      if (apiKey.isEmpty) {
        return _getFallbackNutrition(foodName);
      }

      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: apiKey,
        systemInstruction: Content.system(
          "Saya adalah suatu mesin yang mampu mengidentifikasi nutrisi atau kandungan gizi pada makanan layaknya uji laboratorium makanan. Hal yang bisa diidentifikasi adalah kalori, karbohidrat, lemak, serat, dan protein pada makanan. Satuan dari indikator tersebut berupa gram."
        ),
      );

      final prompt = "Nama makanannya adalah $foodName. Berikan estimasi kandungan gizi dalam format JSON bersih berikut: {\"calories\": \"... kcal\", \"carbohydrates\": \"... g\", \"fat\": \"... g\", \"fiber\": \"... g\", \"protein\": \"... g\"}. Pastikan format JSON valid tanpa markdown code blocks.";
      final response = await model.generateContent([Content.text(prompt)]);
      
      final text = response.text;
      if (text != null && text.trim().isNotEmpty) {
        // Strip markdown backticks if present
        var cleanedText = text.trim();
        if (cleanedText.startsWith("```json")) {
          cleanedText = cleanedText.replaceFirst("```json", "");
        }
        if (cleanedText.endsWith("```")) {
          cleanedText = cleanedText.substring(0, cleanedText.length - 3);
        }
        cleanedText = cleanedText.trim();

        final parsed = json.decode(cleanedText);
        return {
          'calories': parsed['calories']?.toString() ?? 'N/A',
          'carbohydrates': parsed['carbohydrates']?.toString() ?? 'N/A',
          'fat': parsed['fat']?.toString() ?? 'N/A',
          'fiber': parsed['fiber']?.toString() ?? 'N/A',
          'protein': parsed['protein']?.toString() ?? 'N/A',
        };
      }
    } catch (e) {
      print("APIService: Gemini call failed: $e. Falling back to rule-based nutrition estimates.");
    }

    return _getFallbackNutrition(foodName);
  }

  // A helper to generate realistic fallback nutrition values when API is unavailable
  Map<String, String> _getFallbackNutrition(String foodName) {
    final name = foodName.toLowerCase();
    if (name.contains("nasi") || name.contains("rice")) {
      return {
        'calories': '350 kcal',
        'carbohydrates': '75 g',
        'fat': '2.5 g',
        'fiber': '1.2 g',
        'protein': '6 g',
      };
    } else if (name.contains("ayam") || name.contains("chicken")) {
      return {
        'calories': '240 kcal',
        'carbohydrates': '0 g',
        'fat': '14 g',
        'fiber': '0 g',
        'protein': '26 g',
      };
    } else if (name.contains("burger")) {
      return {
        'calories': '295 kcal',
        'carbohydrates': '33 g',
        'fat': '12 g',
        'fiber': '2 g',
        'protein': '17 g',
      };
    } else if (name.contains("lasagna") || name.contains("pasta")) {
      return {
        'calories': '135 kcal',
        'carbohydrates': '28 g',
        'fat': '1.2 g',
        'fiber': '1.8 g',
        'protein': '5 g',
      };
    } else {
      return {
        'calories': '180 kcal',
        'carbohydrates': '22 g',
        'fat': '6 g',
        'fiber': '1.5 g',
        'protein': '4 g',
      };
    }
  }
}
