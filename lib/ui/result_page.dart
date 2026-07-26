import 'dart:io';
import 'package:flutter/material.dart';
import 'package:submission/services/api_service.dart';

class ResultPage extends StatefulWidget {
  final String imagePath;
  final String foodName;
  final String confidence;
  final String apiKey;

  const ResultPage({
    super.key,
    required this.imagePath,
    required this.foodName,
    required this.confidence,
    required this.apiKey,
  });

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final APIService _apiService = APIService();

  bool _isLoading = true;
  Map<String, dynamic>? _recipe;
  Map<String, String>? _nutrition;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final recipeFuture = _apiService.fetchRecipeFromMealDB(widget.foodName);
      final nutritionFuture = _apiService.fetchNutritionFromGemini(widget.foodName, widget.apiKey);

      final results = await Future.wait([recipeFuture, nutritionFuture]);

      setState(() {
        _recipe = results[0] as Map<String, dynamic>?;
        _nutrition = results[1] as Map<String, String>?;
        _isLoading = false;
      });
    } catch (e) {
      print("ResultPage: Error loading API data: $e");
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.deepPurple, Colors.indigo],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        title: const Text(
          'Analysis Results',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(icon: Icon(Icons.analytics), text: "Nutrition & Prediction"),
            Tab(icon: Icon(Icons.restaurant_menu), text: "MealDB Recipe"),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.deepPurple),
                  SizedBox(height: 16),
                  Text("Fetching recipe and Gemini nutrition details...", style: TextStyle(fontWeight: FontWeight.w500)),
                ],
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _buildNutritionTab(),
                _buildRecipeTab(),
              ],
            ),
    );
  }

  Widget _buildNutritionTab() {
    final nutrition = _nutrition ?? {
      'calories': 'N/A',
      'carbohydrates': 'N/A',
      'fat': 'N/A',
      'fiber': 'N/A',
      'protein': 'N/A',
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Food Image
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 220,
              child: Image.file(
                File(widget.imagePath),
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 2. Prediction Result
          Card(
            elevation: 3,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Text(
                    widget.foodName.toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22, color: Colors.deepPurple),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.bolt, color: Colors.amber),
                      const SizedBox(width: 4),
                      Text(
                        "Confidence Score: ${widget.confidence}",
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Colors.grey[700]),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 3. Nutrition Facts Card (Gemini API)
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Colors.deepPurple, width: 1.5),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.health_and_safety, color: Colors.green),
                      SizedBox(width: 8),
                      Text(
                        "NUTRITION FACTS (Gemini AI)",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.green),
                      ),
                    ],
                  ),
                  const Divider(thickness: 1.5, height: 24),
                  _buildNutritionRow("Calories", nutrition['calories']!),
                  const Divider(),
                  _buildNutritionRow("Carbohydrates", nutrition['carbohydrates']!),
                  const Divider(),
                  _buildNutritionRow("Protein", nutrition['protein']!),
                  const Divider(),
                  _buildNutritionRow("Fat", nutrition['fat']!),
                  const Divider(),
                  _buildNutritionRow("Fiber", nutrition['fiber']!),
                  const SizedBox(height: 8),
                  if (widget.apiKey.isEmpty)
                    Text(
                      "*Showing rule-based estimates. Configure your Gemini API Key on the home page for real-time AI nutrition facts.",
                      style: TextStyle(color: Colors.grey[600], fontSize: 10, fontStyle: FontStyle.italic),
                      textAlign: TextAlign.center,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNutritionRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.deepPurple)),
        ],
      ),
    );
  }

  Widget _buildRecipeTab() {
    if (_recipe == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.no_meals, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text(
                "No recipe found on MealDB for '${widget.foodName}'",
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    final recipe = _recipe!;
    final List<String> ingredients = List<String>.from(recipe['ingredients'] ?? []);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Recipe Header card
          Card(
            clipBehavior: Clip.antiAlias,
            elevation: 3,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (recipe['thumbnail'].toString().isNotEmpty)
                  Image.network(
                    recipe['thumbnail'],
                    height: 200,
                    fit: BoxFit.cover,
                    errorBuilder: (ctx, err, stack) => const SizedBox(),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    recipe['name'],
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Ingredients Card
          Card(
            elevation: 3,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    "Ingredients",
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Colors.indigo),
                  ),
                  const SizedBox(height: 12),
                  if (ingredients.isEmpty)
                    const Text("No ingredients list available.")
                  else
                    ...ingredients.map((item) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle_outline, color: Colors.indigo, size: 18),
                              const SizedBox(width: 8),
                              Expanded(child: Text(item, style: const TextStyle(fontSize: 14))),
                            ],
                          ),
                        )),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Instructions Card
          Card(
            elevation: 3,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    "Instructions",
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Colors.indigo),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    recipe['instructions'],
                    style: const TextStyle(fontSize: 14, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
