import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../../data/officer_repository.dart';
import '../../services/launcher.dart';
import '../../widgets/common.dart';

/// One payslip, shown inside the app with pinch-to-zoom.
class PayslipViewerScreen extends StatefulWidget {
  const PayslipViewerScreen({super.key, required this.payslip, required this.title});
  final Payslip payslip;
  final String title;

  @override
  State<PayslipViewerScreen> createState() => _PayslipViewerScreenState();
}

class _PayslipViewerScreenState extends State<PayslipViewerScreen> {
  PdfControllerPinch? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final res = await (await client.getUrl(Uri.parse(widget.payslip.url))).close();
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final bytes = BytesBuilder();
      await for (final chunk in res) {
        bytes.add(chunk);
      }
      client.close();
      if (!mounted) return;
      setState(() => _controller = PdfControllerPinch(document: PdfDocument.openData(bytes.takeBytes())));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Open in another app',
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () => Launcher.document(context, widget.payslip.url),
          ),
        ],
      ),
      body: _failed
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: EmptyState(icon: Icons.cloud_off_rounded, title: 'Payslip not available', message: 'Check your connection and try again.'),
              ),
            )
          : _controller == null
              ? const Center(child: CircularProgressIndicator())
              : PdfViewPinch(controller: _controller!),
    );
  }
}
