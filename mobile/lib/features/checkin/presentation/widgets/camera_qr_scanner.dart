import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_button.dart';

/// What the scan screen draws over the camera. Only the scanner knows whether the camera works, so it decides
/// which of the two to show.
class ScannerOverlays {
  const ScannerOverlays({required this.guide, this.problemHeader});

  /// Viewfinder and instructions, shown only while the camera works.
  final Widget guide;

  /// What stays on top of the "cannot open the camera" message (the picked session).
  final Widget? problemHeader;
}

/// Builds the camera view that reports every QR text it reads. Replaced in tests, where there is no camera.
typedef QrScannerBuilder = Widget Function(BuildContext context, ValueChanged<String> onCode, ScannerOverlays overlays);

Widget cameraQrScannerBuilder(BuildContext context, ValueChanged<String> onCode, ScannerOverlays overlays) =>
    CameraQrScanner(onCode: onCode, overlays: overlays);

/// Live camera preview reading QR codes (back camera). Explains what to do when the camera cannot be used.
class CameraQrScanner extends StatefulWidget {
  const CameraQrScanner({super.key, required this.onCode, required this.overlays});

  final ValueChanged<String> onCode;
  final ScannerOverlays overlays;

  @override
  State<CameraQrScanner> createState() => _CameraQrScannerState();
}

class _CameraQrScannerState extends State<CameraQrScanner> {
  late final MobileScannerController _controller = MobileScannerController(formats: const <BarcodeFormat>[BarcodeFormat.qrCode]);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final text = barcode.rawValue;
      if (text != null && text.isNotEmpty) {
        widget.onCode(text);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MobileScanner(
      controller: _controller,
      onDetect: _onDetect,
      overlayBuilder: (context, _) => widget.overlays.guide,
      errorBuilder: (context, error, _) =>
          CameraProblemView(code: error.errorCode, onRetry: _controller.start, header: widget.overlays.problemHeader),
    );
  }
}

/// Replaces the preview when the camera cannot be used: why, and the way to try again.
class CameraProblemView extends StatelessWidget {
  const CameraProblemView({super.key, required this.code, required this.onRetry, this.header});

  final MobileScannerErrorCode code;
  final VoidCallback onRetry;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final message = switch (code) {
      MobileScannerErrorCode.permissionDenied =>
        'Ứng dụng chưa được cấp quyền camera. Hãy bật quyền camera trong Cài đặt của điện thoại rồi thử lại.',
      MobileScannerErrorCode.unsupported => 'Thiết bị này không có camera để quét mã. Hãy nhờ lễ tân check-in hộ.',
      _ => 'Không mở được camera. Hãy thử lại, hoặc nhờ lễ tân check-in hộ.',
    };
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (header != null) Positioned(top: 16, left: 24, right: 24, child: Center(child: header)),
          Center(
            child: SingleChildScrollView(
              // Clear of the header above and the "type the code" button below.
              padding: const EdgeInsets.fromLTRB(32, 72, 32, 96),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(HvpIcons.cameraOff, size: 52, color: Colors.white70),
                  const SizedBox(height: 16),
                  Text(message, style: t.body.copyWith(color: Colors.white), textAlign: TextAlign.center),
                  if (code != MobileScannerErrorCode.unsupported) ...<Widget>[
                    const SizedBox(height: 20),
                    HvpButton.primary(label: 'Thử lại', onPressed: onRetry),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
