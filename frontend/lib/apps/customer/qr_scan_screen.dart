import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/models/booking_prefill.dart';
import '../../core/theme/kemekem_theme.dart';
import 'booking_flow_screen.dart';

/// Scans branch QR codes and opens booking with pre-filled branch.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  bool _handled = false;

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || raw.isEmpty) return;

    final branchId = _parseBranchId(raw);
    if (branchId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unrecognized QR code')),
      );
      return;
    }

    _handled = true;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => BookingFlowScreen(prefill: BookingPrefill(branchId: branchId)),
      ),
    );
  }

  String? _parseBranchId(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri != null) {
      final fromQuery = uri.queryParameters['branchId'] ?? uri.queryParameters['branch'];
      if (fromQuery != null && fromQuery.isNotEmpty) return fromQuery;
      final segments = uri.pathSegments;
      if (segments.isNotEmpty) return segments.last;
    }
    final uuid =
        RegExp(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', caseSensitive: false).firstMatch(raw);
    return uuid?.group(0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KemekemColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Scan branch QR'),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(onDetect: _onDetect),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              color: Colors.black87,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Text(
                'Point camera at a Kemekem branch QR code to instant-book',
                textAlign: TextAlign.center,
                style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.w600, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
