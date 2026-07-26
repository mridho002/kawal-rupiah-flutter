import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:camera/camera.dart';
import 'package:submission/controller/home_controller.dart';
import 'package:submission/services/ml_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  bool _isCameraMode = false;
  bool _isCameraInitializing = false;
  final TextEditingController _apiKeyController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Initialize ML service
    MLService().initialize();
    
    // Set API Key text field listener
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = context.read<HomeController>();
      _apiKeyController.text = controller.geminiApiKey;
    });
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _toggleCameraMode() async {
    if (_isCameraMode) {
      // Turn off camera mode
      setState(() {
        _isCameraMode = false;
      });
      await _cameraController?.dispose();
      _cameraController = null;
    } else {
      // Turn on camera mode
      setState(() {
        _isCameraInitializing = true;
      });
      try {
        _cameras = await availableCameras();
        if (_cameras != null && _cameras!.isNotEmpty) {
          _cameraController = CameraController(
            _cameras![0],
            ResolutionPreset.medium,
            enableAudio: false,
          );
          await _cameraController!.initialize();
          setState(() {
            _isCameraMode = true;
            _isCameraInitializing = false;
          });
        } else {
          setState(() {
            _isCameraInitializing = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("No cameras available on this device")),
          );
        }
      } catch (e) {
        setState(() {
          _isCameraInitializing = false;
        });
        print("Camera initialization error: $e");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to initialize camera: $e")),
        );
      }
    }
  }

  Future<void> _captureFromFeed() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    try {
      final XFile file = await _cameraController!.takePicture();
      if (mounted) {
        final controller = context.read<HomeController>();
        controller.setImagePath(file.path);
        // Automatically run prediction
        await controller.analyzeImage(context);
      }
    } catch (e) {
      print("Error capturing from feed: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Capture failed: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HomeController>();

    return Scaffold(
      appBar: AppBar(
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
          '📸 Food Recognizer App',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isCameraMode ? Icons.image : Icons.videocam,
              color: Colors.white,
            ),
            tooltip: _isCameraMode ? "Switch to Gallery Mode" : "Switch to Live Camera Feed",
            onPressed: _isCameraInitializing ? null : _toggleCameraMode,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Gemini API Key Input Card
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                  child: Row(
                    children: [
                      const Icon(Icons.key, color: Colors.deepPurple),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _apiKeyController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            hintText: 'Gemini API Key (Optional)',
                            border: InputBorder.none,
                          ),
                          onChanged: (val) {
                            controller.setGeminiApiKey(val.trim());
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2. Main Content Area (Camera Stream or Gallery Image Display)
              Expanded(
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  elevation: 5,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: _isCameraMode
                      ? _buildCameraFeed()
                      : _buildGalleryView(controller),
                ),
              ),
              const SizedBox(height: 20),

              // 3. Action Buttons
              if (!_isCameraMode) ...[
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: controller.isAnalyzing
                            ? null
                            : () => controller.pickImage(ImageSource.camera, context),
                        icon: const Icon(Icons.photo_camera),
                        label: const Text("Take Photo", style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.indigo,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: controller.isAnalyzing
                            ? null
                            : () => controller.pickImage(ImageSource.gallery, context),
                        icon: const Icon(Icons.photo_library),
                        label: const Text("Pick Gallery", style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (controller.selectedImagePath != null)
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: controller.isAnalyzing
                        ? null
                        : () => controller.analyzeImage(context),
                    child: controller.isAnalyzing
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text("Analyze Selected Image", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
              ] else ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: controller.isAnalyzing ? null : _captureFromFeed,
                  icon: const Icon(Icons.camera),
                  label: const Text("Capture & Analyze", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraFeed() {
    if (_isCameraInitializing) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text("Initializing camera stream..."),
          ],
        ),
      );
    }

    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return const Center(child: Text("Camera unavailable"));
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        CameraPreview(_cameraController!),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.redAccent.withOpacity(0.5), width: 3),
          ),
        ),
        Positioned(
          top: 16,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: const BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
            child: const Row(
              children: [
                Icon(Icons.circle, color: Colors.red, size: 12),
                SizedBox(width: 6),
                Text("LIVE STREAM", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGalleryView(HomeController controller) {
    if (controller.isAnalyzing) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.deepPurple),
            SizedBox(height: 16),
            Text("Analyzing food image using background Isolate..."),
          ],
        ),
      );
    }

    if (controller.selectedImagePath != null) {
      return Image.file(
        File(controller.selectedImagePath!),
        fit: BoxFit.cover,
      );
    }

    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.fastfood, size: 80, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            "No image selected yet",
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey, fontSize: 16),
          ),
          SizedBox(height: 8),
          Text(
            "Take a photo, select from gallery,\nor use the video icon to start camera stream.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
