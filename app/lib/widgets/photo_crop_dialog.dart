import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';

/// Reliable per-account cross-screen store for the user's profile photo.
/// Scoped by current account ID/phone so one account's photo never leaks to another.
class ProfilePhotoStore {
  static final ValueNotifier<Uint8List?> bytesNotifier =
      ValueNotifier<Uint8List?>(null);

  static String? _loadedScope;

  static Uint8List? get cachedBytes {
    final curScope = _currentScope();
    if (_loadedScope != null && _loadedScope != curScope) {
      return null;
    }
    return bytesNotifier.value;
  }

  static String _currentScope() {
    final acc = AuthService.cachedAccount;
    if (acc == null) return 'guest';
    final keyPart = acc.id.trim().isNotEmpty
        ? acc.id.trim()
        : (acc.phone.trim().isNotEmpty ? acc.phone.trim() : acc.email.trim());
    return '${acc.accountType}_${keyPart.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}';
  }

  static String get _b64Key => 'profile_owner_photo_b64_v2_${_currentScope()}';
  static String get _pathKey => 'profile_owner_photo_path_v2_${_currentScope()}';

  static void clearMemory() {
    _loadedScope = null;
    bytesNotifier.value = null;
  }

  static Future<Uint8List?> load({bool forceReload = false}) async {
    final scope = _currentScope();
    if (!forceReload && _loadedScope == scope && bytesNotifier.value != null) {
      return bytesNotifier.value;
    }
    _loadedScope = scope;
    try {
      final prefs = await SharedPreferences.getInstance();
      final b64 = prefs.getString(_b64Key);
      if (b64 != null && b64.isNotEmpty) {
        final decoded = base64Decode(b64);
        bytesNotifier.value = decoded;
        return decoded;
      }
      final p = prefs.getString(_pathKey);
      if (p != null && p.isNotEmpty && File(p).existsSync()) {
        final b = await File(p).readAsBytes();
        bytesNotifier.value = b;
        return b;
      }
    } catch (_) {}
    bytesNotifier.value = null;
    return null;
  }

  static Future<void> save(Uint8List bytes, {String? path}) async {
    _loadedScope = _currentScope();
    bytesNotifier.value = bytes;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_b64Key, base64Encode(bytes));
      if (path != null && path.isNotEmpty) {
        await prefs.setString(_pathKey, path);
      }
    } catch (_) {}
  }
}

/// Interactive circular photo crop & position dialog.
/// Lets the user drag to reposition and zoom via pinch or slider, then renders
/// the cropped square PNG to bytes (and temp file) and persists via [ProfilePhotoStore].
Future<({String path, Uint8List bytes})?> showPhotoCropPositionDialog(
  BuildContext context, {
  required String sourcePath,
  Uint8List? initialBytes,
  String title = 'ছবি ক্রপ ও পজিশন ঠিক করুন',
}) async {
  Uint8List sourceBytes;
  try {
    sourceBytes = initialBytes ?? await File(sourcePath).readAsBytes();
  } catch (_) {
    return null;
  }
  if (!context.mounted) return null;

  final boundaryKey = GlobalKey();
  final transformCtrl = TransformationController();
  double sliderScale = 1.0;
  bool saving = false;

  final result = await showDialog<({String path, Uint8List bytes})>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        Future<void> captureAndSave() async {
          if (saving) return;
          setDlg(() => saving = true);
          Uint8List finalBytes = sourceBytes;
          String finalPath = sourcePath;
          try {
            final boundary = boundaryKey.currentContext?.findRenderObject()
                as RenderRepaintBoundary?;
            if (boundary != null) {
              final ui.Image image = await boundary.toImage(pixelRatio: 1.15);
              final byteData =
                  await image.toByteData(format: ui.ImageByteFormat.png);
              if (byteData != null) {
                finalBytes = byteData.buffer.asUint8List();
              }
            }
          } catch (_) {
            // Fall back to sourceBytes if boundary capture fails
          }
          try {
            final outFile = File(
              '${Directory.systemTemp.path}${Platform.pathSeparator}cropped_profile_${DateTime.now().millisecondsSinceEpoch}.png',
            );
            await outFile.writeAsBytes(finalBytes, flush: true);
            finalPath = outFile.path;
          } catch (_) {}
          await ProfilePhotoStore.save(finalBytes, path: finalPath);
          if (ctx.mounted) {
            Navigator.pop(ctx, (path: finalPath, bytes: finalBytes));
          }
        }

        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          titlePadding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
          contentPadding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
          title: Row(
            children: [
              const Icon(Icons.crop_rounded,
                  color: PartnerTheme.primaryBlue, size: 21),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipOval(
                child: SizedBox(
                  width: 220,
                  height: 220,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        key: boundaryKey,
                        child: Container(
                          color: const Color(0xFF0F172A),
                          child: InteractiveViewer(
                            transformationController: transformCtrl,
                            boundaryMargin: const EdgeInsets.all(120),
                            minScale: 0.7,
                            maxScale: 3.5,
                            onInteractionEnd: (_) {
                              final currentScale =
                                  transformCtrl.value.getMaxScaleOnAxis();
                              setDlg(() {
                                sliderScale = currentScale.clamp(0.7, 3.0);
                              });
                            },
                            child: Image.memory(
                              sourceBytes,
                              fit: BoxFit.cover,
                              width: 220,
                              height: 220,
                            ),
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: PartnerTheme.primaryBlue,
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.zoom_out_rounded, size: 18),
                  Expanded(
                    child: Slider(
                      value: sliderScale,
                      min: 0.7,
                      max: 3.0,
                      activeColor: PartnerTheme.primaryBlue,
                      onChanged: (v) {
                        setDlg(() {
                          sliderScale = v;
                          final cur = transformCtrl.value.clone();
                          final tx = cur.storage[12];
                          final ty = cur.storage[13];
                          transformCtrl.value = Matrix4.identity()
                            ..translateByDouble(tx, ty, 0.0, 1.0)
                            ..scaleByDouble(v, v, 1.0, 1.0);
                        });
                      },
                    ),
                  ),
                  const Icon(Icons.zoom_in_rounded, size: 18),
                ],
              ),
              Text(
                'ছবি আঙুল দিয়ে সরিয়ে ও জুম করে পছন্দমতো পজিশন সেট করুন',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('বাতিল'),
            ),
            ElevatedButton.icon(
              onPressed: saving ? null : captureAndSave,
              icon: saving
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 18),
              label: const Text('ক্রপ ও সংরক্ষণ'),
              style: ElevatedButton.styleFrom(
                backgroundColor: PartnerTheme.primaryBlue,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        );
      },
    ),
  );
  transformCtrl.dispose();
  return result;
}
