import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img_lib;
import 'package:firebase_ml_model_downloader/firebase_ml_model_downloader.dart';

class MLService {
  static final MLService _instance = MLService._internal();
  factory MLService() => _instance;
  MLService._internal();

  Interpreter? _interpreter;
  List<String>? _labels;
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // 1. Try to load labels from assets
      final labelsData = await rootBundle.loadString('assets/labels.txt');
      _labels = labelsData.split('\n').map((s) => s.trim()).toList();
      print("MLService: Labels loaded successfully. Count: ${_labels?.length}");

      // 2. Try to download or load model via Firebase ML
      try {
        print("MLService: Attempting to load model from Firebase ML...");
        final customModel = await FirebaseModelDownloader.instance.getModel(
          "food_model",
          FirebaseModelDownloadType.localModelUpdateInBackground,
        );
        final modelFile = customModel.file;
        _interpreter = Interpreter.fromFile(modelFile);
        print("MLService: Loaded model from Firebase ML!");
      } catch (e) {
        print("MLService: Firebase ML load failed or not configured: $e. Falling back to local asset model.");
        // Fallback to local asset model
        _interpreter = await Interpreter.fromAsset('assets/food_model.tflite');
        print("MLService: Loaded local fallback model from assets.");
      }

      _isInitialized = true;
    } catch (e) {
      print("MLService: Initialization error: $e");
    }
  }

  // Preprocesses image and runs inference in an isolate
  Future<Map<String, dynamic>> classifyImage(String imagePath) async {
    if (!_isInitialized || _interpreter == null || _labels == null) {
      await initialize();
    }

    if (_interpreter == null || _labels == null) {
      throw Exception("ML Model or labels not initialized");
    }

    // Read the image file bytes
    final imageBytes = await File(imagePath).readAsBytes();

    // Use Isolate.run to execute the heavy work: image decoding, resizing, and inference
    final result = await compute(_runInferenceIsolate, {
      'imageBytes': imageBytes,
      'labels': _labels!,
      'modelAddress': _interpreter!.address,
    });

    return result;
  }

  // This function runs inside the background isolate
  static Map<String, dynamic> _runInferenceIsolate(Map<String, dynamic> args) {
    final Uint8List imageBytes = args['imageBytes'];
    final List<String> labels = args['labels'];
    final int modelAddress = args['modelAddress'];

    // 1. Decode image using image library
    final image = img_lib.decodeImage(imageBytes);
    if (image == null) {
      throw Exception("Failed to decode image");
    }

    // 2. Resize image to 192x192 as required by the model
    final resizedImage = img_lib.copyResize(image, width: 192, height: 192);

    // 3. Extract RGB bytes for uint8 model shape [1, 192, 192, 3]
    var inputBytes = Uint8List(192 * 192 * 3);
    var byteIndex = 0;
    for (var y = 0; y < 192; y++) {
      for (var x = 0; x < 192; x++) {
        final pixel = resizedImage.getPixel(x, y);
        inputBytes[byteIndex++] = pixel.r.toInt();
        inputBytes[byteIndex++] = pixel.g.toInt();
        inputBytes[byteIndex++] = pixel.b.toInt();
      }
    }

    // Reshape input to shape [1, 192, 192, 3]
    final input = inputBytes.reshape([1, 192, 192, 3]);

    // Prepare output buffer of shape [1, 2024]
    final output = List<int>.filled(2024, 0).reshape([1, 2024]);

    // 4. Run inference using the interpreter address
    final interpreter = Interpreter.fromAddress(modelAddress);
    interpreter.run(input, output);

    // 5. Find the best match
    final List<int> probabilities = List<int>.from(output[0]);
    var maxProb = -1;
    var maxIndex = -1;

    for (var i = 0; i < probabilities.length; i++) {
      if (probabilities[i] > maxProb) {
        maxProb = probabilities[i];
        maxIndex = i;
      }
    }

    // Since the outputs are uint8 probabilities (usually 0-255), we calculate the confidence score
    final double confidence = maxProb / 255.0;
    String foodName = "Unknown";
    if (maxIndex >= 0 && maxIndex < labels.length) {
      foodName = labels[maxIndex];
    }

    // Clean up name formatting (remove underscores or KG IDs)
    if (foodName.startsWith('/g/')) {
      foodName = "Unknown Food";
    }

    return {
      'label': foodName,
      'confidence': (confidence * 100).toStringAsFixed(2) + "%",
      'rawScore': confidence,
    };
  }
}
