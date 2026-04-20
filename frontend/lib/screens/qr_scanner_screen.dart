import 'package:flutter/material.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'dart:io';

class QRScannerScreen extends StatefulWidget {
  final Function(String) onQRCodeScanned;

  const QRScannerScreen({
    Key? key,
    required this.onQRCodeScanned,
  }) : super(key: key);

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? controller;
  bool _isScanning = true;
  String? _lastScannedData;

  @override
  void reassemble() {
    super.reassemble();
    if (Platform.isAndroid) {
      controller?.pauseCamera();
    } else if (Platform.isIOS) {
      controller?.resumeCamera();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Code'),
        backgroundColor: Colors.purple.shade400,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () {
              if (controller != null) {
                controller!.flipCamera();
              }
            },
            icon: const Icon(Icons.flip_camera_ios),
            tooltip: "Flip Camera",
          ),
        ],
      ),
      body: Stack(
        children: [
          // QR Scanner View
          QRView(
            key: qrKey,
            onQRViewCreated: _onQRViewCreated,
            overlay: QrScannerOverlayShape(
              borderColor: Colors.purple.shade400,
              borderRadius: 10,
              borderLength: 30,
              borderWidth: 10,
              cutOutSize: MediaQuery.of(context).size.width * 0.8,
            ),
          ),
          
          // Instructions overlay
          Positioned(
            top: 100,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.qr_code_scanner,
                    color: Colors.white,
                    size: 32,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Position QR code within the frame',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'The code will be scanned automatically',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom controls
          Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FloatingActionButton(
                  onPressed: () {
                    if (controller != null) {
                      controller!.pauseCamera();
                    }
                    setState(() {
                      _isScanning = false;
                    });
                  },
                  backgroundColor: Colors.red.shade400,
                  child: const Icon(Icons.pause, color: Colors.white),
                ),
                FloatingActionButton(
                  onPressed: () {
                    if (controller != null) {
                      controller!.resumeCamera();
                    }
                    setState(() {
                      _isScanning = true;
                    });
                  },
                  backgroundColor: Colors.green.shade400,
                  child: const Icon(Icons.play_arrow, color: Colors.white),
                ),
                FloatingActionButton(
                  onPressed: () {
                    if (controller != null) {
                      controller!.toggleFlash();
                    }
                  },
                  backgroundColor: Colors.orange.shade400,
                  child: const Icon(Icons.flash_on, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _onQRViewCreated(QRViewController controller) {
    this.controller = controller;
    controller.scannedDataStream.listen((scanData) {
      if (scanData.code != null && 
          scanData.code != _lastScannedData && 
          _isScanning) {
        _lastScannedData = scanData.code;
        
        // Pause scanning to prevent multiple scans
        controller.pauseCamera();
        setState(() {
          _isScanning = false;
        });

        // Show success dialog
        _showScanSuccessDialog(scanData.code!);
      }
    });
  }

  void _showScanSuccessDialog(String qrData) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 24),
            SizedBox(width: 8),
            Text("QR Code Scanned!"),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Successfully scanned QR code."),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Text(
                qrData.length > 100 
                    ? "${qrData.substring(0, 100)}..." 
                    : qrData,
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Resume scanning
              if (controller != null) {
                controller!.resumeCamera();
              }
              setState(() {
                _isScanning = true;
                _lastScannedData = null;
              });
            },
            child: const Text("Scan Another"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Return the scanned data
              widget.onQRCodeScanned(qrData);
            },
            child: const Text("Use This Code"),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }
}
