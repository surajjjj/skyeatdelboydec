/// Result of image quality checks
class ImageQualityResult {
  /// Whether the image passed all quality checks
  final bool isPassing;

  /// Blur score (0-1, higher means more blurry)
  final double blurScore;

  /// Whether the image has glare
  final bool hasGlare;

  /// Whether the image has low light
  final bool hasLowLight;

  /// Whether the image is rotated
  final bool isRotated;

  /// Whether document edges are detected
  final bool edgesDetected;

  /// List of failure reasons
  final List<String> failures;

  const ImageQualityResult({
    required this.isPassing,
    required this.blurScore,
    required this.hasGlare,
    required this.hasLowLight,
    required this.isRotated,
    required this.edgesDetected,
    required this.failures,
  });

  /// Create a passing result
  factory ImageQualityResult.passing() {
    return const ImageQualityResult(
      isPassing: true,
      blurScore: 0.0,
      hasGlare: false,
      hasLowLight: false,
      isRotated: false,
      edgesDetected: true,
      failures: [],
    );
  }

  /// Create a failing result with reasons
  factory ImageQualityResult.failing({
    double blurScore = 0.5,
    bool hasGlare = true,
    bool hasLowLight = true,
    bool isRotated = true,
    bool edgesDetected = false,
    List<String> failures = const [],
  }) {
    return ImageQualityResult(
      isPassing: false,
      blurScore: blurScore,
      hasGlare: hasGlare,
      hasLowLight: hasLowLight,
      isRotated: isRotated,
      edgesDetected: edgesDetected,
      failures: failures,
    );
  }

  @override
  String toString() {
    return 'ImageQualityResult(isPassing: $isPassing, failures: $failures)';
  }
}