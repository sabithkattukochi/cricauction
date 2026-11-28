import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Interactive Image Cropper & Adjuster with Crop, Tilt (Rotation), and Zoom.
class ImageCropAdjustDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final String title;
  final bool isCircle;

  const ImageCropAdjustDialog({
    super.key,
    required this.imageBytes,
    this.title = 'Adjust Profile Photo',
    this.isCircle = true,
  });

  /// Displays the crop & adjust dialog and returns the cropped base64 string, or null if cancelled.
  static Future<String?> show(
    BuildContext context, {
    required Uint8List imageBytes,
    String title = 'Adjust Profile Photo',
    bool isCircle = true,
  }) {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => ImageCropAdjustDialog(
        imageBytes: imageBytes,
        title: title,
        isCircle: isCircle,
      ),
    );
  }

  @override
  State<ImageCropAdjustDialog> createState() => _ImageCropAdjustDialogState();
}

class _ImageCropAdjustDialogState extends State<ImageCropAdjustDialog> {
  ui.Image? _decodedImage;
  bool _isLoading = true;
  bool _isProcessing = false;

  // Transform controls
  double _scale = 1.0;
  double _tiltAngle = 0.0; // In radians (-pi to pi)
  Offset _offset = Offset.zero;

  // Viewport & crop geometry
  final double _cropSize = 250.0;

  @override
  void initState() {
    super.initState();
    _decodeImage();
  }

  Future<void> _decodeImage() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.imageBytes);
      final frame = await codec.getNextFrame();
      if (mounted) {
        setState(() {
          _decodedImage = frame.image;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error decoding image for crop: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        Navigator.of(context).pop(null);
      }
    }
  }

  void _resetAdjustments() {
    setState(() {
      _scale = 1.0;
      _tiltAngle = 0.0;
      _offset = Offset.zero;
    });
  }

  void _rotateQuarterTurn(bool clockwise) {
    setState(() {
      _tiltAngle += (clockwise ? math.pi / 2 : -math.pi / 2);
      // Normalize between -pi and pi
      while (_tiltAngle > math.pi) {
        _tiltAngle -= 2 * math.pi;
      }
      while (_tiltAngle < -math.pi) {
        _tiltAngle += 2 * math.pi;
      }
    });
  }

  Future<void> _applyCropAndFinish() async {
    if (_decodedImage == null) return;
    setState(() => _isProcessing = true);

    try {
      const int outputDimension = 512;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, outputDimension.toDouble(), outputDimension.toDouble()),
      );

      // Clip canvas to circle if requested
      if (widget.isCircle) {
        final path = Path()
          ..addOval(Rect.fromLTWH(0, 0, outputDimension.toDouble(), outputDimension.toDouble()));
        canvas.clipPath(path);
      }

      // Scaling factor from on-screen crop box to 512x512 output
      final double factor = outputDimension / _cropSize;

      canvas.scale(factor, factor);
      // Center the origin at the center of the crop square
      canvas.translate(_cropSize / 2, _cropSize / 2);

      // Apply user transform (offset, tilt angle, scale)
      canvas.translate(_offset.dx, _offset.dy);
      canvas.rotate(_tiltAngle);
      canvas.scale(_scale, _scale);

      // Draw the decoded image centered
      final srcRect = Rect.fromLTWH(0, 0, _decodedImage!.width.toDouble(), _decodedImage!.height.toDouble());
      final dstRect = Rect.fromCenter(
        center: Offset.zero,
        width: _decodedImage!.width.toDouble(),
        height: _decodedImage!.height.toDouble(),
      );

      final paint = Paint()..filterQuality = ui.FilterQuality.high;
      canvas.drawImageRect(_decodedImage!, srcRect, dstRect, paint);

      final picture = recorder.endRecording();
      final ui.Image croppedImage = await picture.toImage(outputDimension, outputDimension);
      final ByteData? byteData = await croppedImage.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        final Uint8List pngBytes = byteData.buffer.asUint8List();
        final String base64String = base64Encode(pngBytes);
        if (mounted) {
          Navigator.of(context).pop(base64String);
        }
      } else {
        throw Exception('Failed to convert cropped image to PNG byte data');
      }
    } catch (e) {
      debugPrint('Error applying crop: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cropping image: $e'), backgroundColor: Colors.red),
        );
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final degrees = (_tiltAngle * 180 / math.pi).round();

    return Dialog(
      backgroundColor: const Color(0xFF1E2421),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.crop_rotate_rounded, color: Color(0xFFD48B00), size: 22),
                      const SizedBox(width: 8),
                      Text(
                        widget.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
                    tooltip: 'Reset Adjustments',
                    onPressed: _resetAdjustments,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Interactive Cropping Viewport
              Container(
                width: _cropSize + 30,
                height: _cropSize + 30,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFFD48B00)))
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: GestureDetector(
                          onPanUpdate: (details) {
                            setState(() {
                              _offset += details.delta;
                            });
                          },
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Transformed image
                              if (_decodedImage != null)
                                Transform.translate(
                                  offset: _offset,
                                  child: Transform.rotate(
                                    angle: _tiltAngle,
                                    child: Transform.scale(
                                      scale: _scale,
                                      child: RawImage(
                                        image: _decodedImage,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                ),

                              // Shaded mask with clear crop window & grid
                              IgnorePointer(
                                child: CustomPaint(
                                  size: Size(_cropSize + 30, _cropSize + 30),
                                  painter: _CropOverlayPainter(
                                    cropSize: _cropSize,
                                    isCircle: widget.isCircle,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Drag image to position • Adjust sliders below',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),

              const SizedBox(height: 12),

              // Zoom Slider
              Row(
                children: [
                  const Icon(Icons.zoom_in_rounded, size: 18, color: Colors.white70),
                  const SizedBox(width: 8),
                  const Text('Zoom', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  Expanded(
                    child: Slider(
                      value: _scale,
                      min: 0.5,
                      max: 3.5,
                      divisions: 30,
                      activeColor: const Color(0xFFD48B00),
                      inactiveColor: Colors.white24,
                      onChanged: (val) => setState(() => _scale = val),
                    ),
                  ),
                  Text(
                    '${(_scale * 100).toInt()}%',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontFamily: 'monospace'),
                  ),
                ],
              ),

              // Tilt / Rotate Angle Slider
              Row(
                children: [
                  const Icon(Icons.rotate_right_rounded, size: 18, color: Colors.white70),
                  const SizedBox(width: 8),
                  const Text('Tilt', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  Expanded(
                    child: Slider(
                      value: _tiltAngle,
                      min: -math.pi,
                      max: math.pi,
                      divisions: 72,
                      activeColor: const Color(0xFF0F5A38),
                      inactiveColor: Colors.white24,
                      onChanged: (val) => setState(() => _tiltAngle = val),
                    ),
                  ),
                  Text(
                    '$degrees°',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontFamily: 'monospace'),
                  ),
                ],
              ),

              // Quick 90-degree rotate actions
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: const BorderSide(color: Colors.white24),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    icon: const Icon(Icons.rotate_left_rounded, size: 16),
                    label: const Text('90° Left', style: TextStyle(fontSize: 11)),
                    onPressed: () => _rotateQuarterTurn(false),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: const BorderSide(color: Colors.white24),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    icon: const Icon(Icons.rotate_right_rounded, size: 16),
                    label: const Text('90° Right', style: TextStyle(fontSize: 11)),
                    onPressed: () => _rotateQuarterTurn(true),
                  ),
                ],
              ),

              const SizedBox(height: 16),
              const Divider(color: Colors.white12, height: 1),
              const SizedBox(height: 14),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isProcessing ? null : () => Navigator.of(context).pop(null),
                    style: TextButton.styleFrom(foregroundColor: Colors.white60),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F5A38),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                    icon: _isProcessing
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Crop & Apply', style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: _isProcessing ? null : _applyCropAndFinish,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom painter for dimmed background outside crop aperture with alignment grid
class _CropOverlayPainter extends CustomPainter {
  final double cropSize;
  final bool isCircle;

  _CropOverlayPainter({required this.cropSize, required this.isCircle});

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPaint = Paint()..color = Colors.black.withValues(alpha: 0.6);
    final borderPaint = Paint()
      ..color = const Color(0xFFD48B00)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    final cropRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: cropSize,
      height: cropSize,
    );

    // Darkened backdrop with aperture hole
    final backgroundPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final aperturePath = Path();

    if (isCircle) {
      aperturePath.addOval(cropRect);
    } else {
      aperturePath.addRRect(RRect.fromRectAndRadius(cropRect, const Radius.circular(14)));
    }

    final combinedPath = Path.combine(PathOperation.difference, backgroundPath, aperturePath);
    canvas.drawPath(combinedPath, backgroundPaint);

    // Draw aperture border
    canvas.drawPath(aperturePath, borderPaint);

    // Rule of thirds grid lines inside crop window
    final thirdW = cropSize / 3;
    final thirdH = cropSize / 3;

    canvas.save();
    canvas.clipPath(aperturePath);
    // Vertical grid lines
    canvas.drawLine(Offset(cropRect.left + thirdW, cropRect.top), Offset(cropRect.left + thirdW, cropRect.bottom), gridPaint);
    canvas.drawLine(Offset(cropRect.left + 2 * thirdW, cropRect.top), Offset(cropRect.left + 2 * thirdW, cropRect.bottom), gridPaint);
    // Horizontal grid lines
    canvas.drawLine(Offset(cropRect.left, cropRect.top + thirdH), Offset(cropRect.right, cropRect.top + thirdH), gridPaint);
    canvas.drawLine(Offset(cropRect.left, cropRect.top + 2 * thirdH), Offset(cropRect.right, cropRect.top + 2 * thirdH), gridPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) {
    return oldDelegate.cropSize != cropSize || oldDelegate.isCircle != isCircle;
  }
}
