import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:submission/services/ml_service.dart';
import 'package:submission/ui/result_page.dart';

class HomeController extends ChangeNotifier {
  final ImagePicker _picker = ImagePicker();
  final MLService _mlService = MLService();

  String? _selectedImagePath;
  bool _isAnalyzing = false;
  Map<String, dynamic>? _analysisResult;
  String _geminiApiKey = ""; // Can be set dynamically by the user

  String? get selectedImagePath => _selectedImagePath;
  bool get isAnalyzing => _isAnalyzing;
  Map<String, dynamic>? get analysisResult => _analysisResult;
  String get geminiApiKey => _geminiApiKey;

  void setGeminiApiKey(String key) {
    _geminiApiKey = key;
    notifyListeners();
  }

  // Pick image from Gallery or Camera
  Future<void> pickImage(ImageSource source, BuildContext context) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1000,
        maxHeight: 1000,
      );

      if (pickedFile != null) {
        // Crop the picked image (Skilled Kriteria 1)
        final croppedFile = await ImageCropper().cropImage(
          sourcePath: pickedFile.path,
          uiSettings: [
            AndroidUiSettings(
              toolbarTitle: 'Crop Food Image',
              toolbarColor: Theme.of(context).colorScheme.primary,
              toolbarWidgetColor: Colors.white,
              initAspectRatio: CropAspectRatioPreset.original,
              lockAspectRatio: false,
            ),
            IOSUiSettings(
              title: 'Crop Food Image',
            ),
          ],
        );

        if (croppedFile != null) {
          _selectedImagePath = croppedFile.path;
          _analysisResult = null;
          notifyListeners();
          
          // Auto-analyze after picking and cropping
          await analyzeImage(context);
        }
      }
    } catch (e) {
      print("HomeController: Error picking image: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error picking image: $e")),
      );
    }
  }

  // Direct set image path (for example from camera feed stream)
  void setImagePath(String path) {
    _selectedImagePath = path;
    _analysisResult = null;
    notifyListeners();
  }

  // Analyze the selected image
  Future<void> analyzeImage(BuildContext context) async {
    if (_selectedImagePath == null) return;

    _isAnalyzing = true;
    notifyListeners();

    try {
      // Run inference in background isolate
      final result = await _mlService.classifyImage(_selectedImagePath!);
      _analysisResult = result;
      _isAnalyzing = false;
      notifyListeners();

      // Navigate to ResultPage
      if (context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ResultPage(
              imagePath: _selectedImagePath!,
              foodName: result['label'] ?? 'Unknown',
              confidence: result['confidence'] ?? '0.00%',
              apiKey: _geminiApiKey,
            ),
          ),
        );
      }
    } catch (e) {
      _isAnalyzing = false;
      notifyListeners();
      print("HomeController: Inference error: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Inference error: $e")),
        );
      }
    }
  }

  void goToResultPage(BuildContext context) {
    if (_selectedImagePath != null && _analysisResult != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ResultPage(
            imagePath: _selectedImagePath!,
            foodName: _analysisResult!['label'] ?? 'Unknown',
            confidence: _analysisResult!['confidence'] ?? '0.00%',
            apiKey: _geminiApiKey,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please pick and analyze an image first")),
      );
    }
  }
}
