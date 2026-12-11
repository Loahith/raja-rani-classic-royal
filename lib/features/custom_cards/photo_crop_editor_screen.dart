import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/models/role.dart';
import '../../core/services/custom_card_image_processor.dart';
import '../../core/services/photo_picker_service.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_chit_card.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Returned result after cropping and optimizing a role portrait.
class PhotoCropEditorResult {
  const PhotoCropEditorResult({
    required this.processed,
    required this.zoom,
    required this.panX,
    required this.panY,
  });

  final ProcessedPortraitResult processed;
  final double zoom;
  final double panX;
  final double panY;
}

/// Interactive portrait crop, zoom, pan, and live royal-card preview editor.
class PhotoCropEditorScreen extends StatefulWidget {
  const PhotoCropEditorScreen({
    super.key,
    required this.role,
    required this.sourceBytes,
    this.initialZoom = 1.0,
    this.initialPanX = 0.0,
    this.initialPanY = 0.0,
    this.allowRetake = false,
    this.photoPickerService,
  });

  final RoleType role;
  final Uint8List sourceBytes;
  final double initialZoom;
  final double initialPanX;
  final double initialPanY;
  final bool allowRetake;
  final PhotoPickerService? photoPickerService;

  @override
  State<PhotoCropEditorScreen> createState() => _PhotoCropEditorScreenState();
}

class _PhotoCropEditorScreenState extends State<PhotoCropEditorScreen> {
  late Uint8List _activeBytes;
  ui.Image? _decodedPreviewImage;
  String? _loadError;
  bool _loading = true;
  bool _saving = false;

  late double _zoom;
  late double _panX;
  late double _panY;
  double _gestureStartZoom = 1.0;

  @override
  void initState() {
    super.initState();
    _activeBytes = widget.sourceBytes;
    _zoom = widget.initialZoom.clamp(1.0, 4.0);
    _panX = widget.initialPanX.clamp(-1.0, 1.0);
    _panY = widget.initialPanY.clamp(-1.0, 1.0);
    _decodePreviewImage(_activeBytes);
  }

  @override
  void dispose() {
    _decodedPreviewImage?.dispose();
    super.dispose();
  }

  Future<void> _decodePreviewImage(Uint8List bytes) async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    ui.Codec? codec;
    try {
      await CustomCardImageProcessor.validateImageBytes(bytes);
      codec = await ui.instantiateImageCodec(bytes, targetWidth: 1000);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      _decodedPreviewImage?.dispose();
      setState(() {
        _decodedPreviewImage = frame.image;
        _loading = false;
      });
    } on CustomCardImageException catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e.message;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadError = 'Unable to load selected photo preview.';
          _loading = false;
        });
      }
    } finally {
      codec?.dispose();
    }
  }

  void _resetCrop() {
    GameScope.of(context).playUiClick();
    setState(() {
      _zoom = 1.0;
      _panX = 0.0;
      _panY = 0.0;
    });
  }

  Future<void> _retakeCameraPhoto() async {
    final picker = widget.photoPickerService ?? ImagePickerPhotoService();
    GameScope.of(context).playUiClick();
    final result = await picker.pickPhoto(PhotoSelectionSource.camera);
    if (!mounted) return;
    if (result.status == PhotoPickStatus.picked && result.bytes != null) {
      _activeBytes = result.bytes!;
      _zoom = 1.0;
      _panX = 0.0;
      _panY = 0.0;
      await _decodePreviewImage(_activeBytes);
    } else if (result.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.errorMessage!)),
      );
    }
  }

  Future<void> _saveCroppedPortrait() async {
    if (_saving || _loading || _loadError != null) return;
    final game = GameScope.of(context);
    game.playUiClick();
    setState(() => _saving = true);
    try {
      final processed = await CustomCardImageProcessor.cropAndOptimize(
        sourceBytes: _activeBytes,
        zoom: _zoom,
        panX: _panX,
        panY: _panY,
      );
      if (!mounted) return;
      Navigator.pop(
        context,
        PhotoCropEditorResult(
          processed: processed,
          zoom: _zoom,
          panX: _panX,
          panY: _panY,
        ),
      );
    } on CustomCardImageException catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to crop and optimize photo. Please try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleDef = RoleCatalog.of(widget.role);

    return RoyalScaffold(
      title: 'Frame ${roleDef.displayName} Card',
      scene: PalaceScene.royalCourtReveal,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: RoyalTheme.royalGold.withValues(alpha: 0.4),
              ),
            ),
            child: const Text(
              'Drag to reposition & pinch or slide to zoom inside the royal card frame.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: RoyalTheme.creamText,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Center(
              child: _loading
                  ? const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: RoyalTheme.brightGold),
                        SizedBox(height: 10),
                        Text(
                          'Preparing portrait...',
                          style: TextStyle(color: RoyalTheme.creamText),
                        ),
                      ],
                    )
                  : _loadError != null
                      ? Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.broken_image_rounded,
                                  color: RoyalTheme.crimsonAlert,
                                  size: 46,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _loadError!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: RoyalTheme.creamText,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final maxH = constraints.maxHeight;
                            final maxW = constraints.maxWidth;
                            final cardH = math.min(maxH, maxW / RoyalRoleCard.cardAspectRatio);
                            final cardW = cardH * RoyalRoleCard.cardAspectRatio;

                            return GestureDetector(
                              key: const ValueKey('crop_editor_gesture_area'),
                              onScaleStart: (_) {
                                _gestureStartZoom = _zoom;
                              },
                              onScaleUpdate: (details) {
                                setState(() {
                                  if (details.scale != 1.0) {
                                    _zoom = (_gestureStartZoom * details.scale)
                                        .clamp(1.0, 4.0);
                                  }
                                  final sensX = 2.0 / math.max(120.0, cardW * 0.7);
                                  final sensY = 2.0 / math.max(160.0, cardH * 0.5);
                                  _panX = (_panX + details.focalPointDelta.dx * sensX)
                                      .clamp(-1.0, 1.0);
                                  _panY = (_panY + details.focalPointDelta.dy * sensY)
                                      .clamp(-1.0, 1.0);
                                });
                              },
                              child: Container(
                                width: cardW,
                                height: cardH,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFFFF0A8),
                                    width: 2.4,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x66FFD54F),
                                      blurRadius: 24,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: RoyalCardFaceArtwork(
                                    role: widget.role,
                                    customPortraitOverlay: Align(
                                      alignment: const Alignment(0, 0.04),
                                      child: FractionallySizedBox(
                                        widthFactor: 0.72,
                                        heightFactor: 0.54,
                                        child: CustomPaint(
                                          key: const ValueKey('crop_preview_canvas'),
                                          painter: _LiveCropPreviewPainter(
                                            image: _decodedPreviewImage!,
                                            zoom: _zoom,
                                            panX: _panX,
                                            panY: _panY,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.zoom_in_rounded,
                        color: RoyalTheme.brightGold,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Zoom',
                        style: TextStyle(
                          color: RoyalTheme.creamText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          key: const ValueKey('crop_zoom_slider'),
                          min: 1.0,
                          max: 4.0,
                          value: _zoom,
                          onChanged: (_loading || _loadError != null)
                              ? null
                              : (val) => setState(() => _zoom = val),
                        ),
                      ),
                      Text(
                        '${_zoom.toStringAsFixed(1)}x',
                        style: const TextStyle(
                          color: RoyalTheme.brightGold,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton.icon(
                        key: const ValueKey('crop_reset_button'),
                        onPressed: (_loading || _loadError != null)
                            ? null
                            : _resetCrop,
                        icon: const Icon(Icons.center_focus_strong_rounded, size: 18),
                        label: const Text('Reset Crop'),
                      ),
                      if (widget.allowRetake)
                        TextButton.icon(
                          key: const ValueKey('crop_retake_button'),
                          onPressed: _saving ? null : _retakeCameraPhoto,
                          icon: const Icon(Icons.camera_alt_rounded, size: 18),
                          label: const Text('Retake Photo'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: RoyalSecondaryButton(
                  label: 'Cancel',
                  onPressed: _saving ? null : () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: RoyalPrimaryButton(
                  key: const ValueKey('crop_save_button'),
                  label: _saving ? 'Saving...' : 'Save Portrait',
                  icon: Icons.check_circle_rounded,
                  onPressed: (_saving || _loading || _loadError != null)
                      ? null
                      : _saveCroppedPortrait,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LiveCropPreviewPainter extends CustomPainter {
  const _LiveCropPreviewPainter({
    required this.image,
    required this.zoom,
    required this.panX,
    required this.panY,
  });

  final ui.Image image;
  final double zoom;
  final double panX;
  final double panY;

  @override
  void paint(Canvas canvas, Size size) {
    final srcRect = CustomCardImageProcessor.computeSourceCropRect(
      srcW: image.width.toDouble(),
      srcH: image.height.toDouble(),
      targetAspectRatio: size.width / math.max(1.0, size.height),
      zoom: zoom,
      panX: panX,
      panY: panY,
    );
    final dstRect = Offset.zero & size;
    canvas.drawImageRect(
      image,
      srcRect,
      dstRect,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant _LiveCropPreviewPainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.zoom != zoom ||
      oldDelegate.panX != panX ||
      oldDelegate.panY != panY;
}
