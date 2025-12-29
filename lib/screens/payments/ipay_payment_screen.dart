import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/services/ipay_service.dart';

/// Screen to display iPay payment form in WebView
class IPayPaymentScreen extends StatefulWidget {
  final Invoice invoice;

  const IPayPaymentScreen({super.key, required this.invoice});

  @override
  State<IPayPaymentScreen> createState() => _IPayPaymentScreenState();
}

class _IPayPaymentScreenState extends State<IPayPaymentScreen> {
  WebViewController? _controller;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initializePayment();
  }

  Future<void> _initializePayment() async {
    try {
      // Get payment HTML form from iPay service
      final iPayService = IPayService();
      final htmlContent = await iPayService.createTransaction(
        invoiceNumber: widget.invoice.invoiceNumber,
        amount: widget.invoice.subtotal,
        currency: widget.invoice.currency,
        customerName: widget.invoice.customerName,
        customerEmail: widget.invoice.customerEmail,
        customerPhone: widget.invoice.customerPhone ?? '',
      );

      // Initialize WebView controller
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageStarted: (String url) {
              print('Page started loading: $url');
            },
            onPageFinished: (String url) {
              if (mounted) {
                setState(() => _isLoading = false);
              }
              print('Page finished loading: $url');
            },
            onWebResourceError: (WebResourceError error) {
              print('Web resource error: ${error.description}');
            },
            onNavigationRequest: (NavigationRequest request) {
              // Check for return/cancel URLs
              if (request.url.contains('machantaxi.com')) {
                if (request.url.contains('return')) {
                  _handlePaymentSuccess();
                  return NavigationDecision.prevent;
                } else if (request.url.contains('cancel')) {
                  _handlePaymentCancel();
                  return NavigationDecision.prevent;
                }
              }
              return NavigationDecision.navigate;
            },
          ),
        )
        ..loadHtmlString(htmlContent); // Load HTML content directly

      if (mounted) {
        setState(() {
          _controller = controller;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _handlePaymentSuccess() {
    Navigator.of(context).pop(true);
  }

  void _handlePaymentCancel() {
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('iPay Payment'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 48,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Error loading payment',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
            )
          : _controller == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                WebViewWidget(controller: _controller!),
                if (_isLoading)
                  const Center(child: CircularProgressIndicator()),
              ],
            ),
    );
  }
}
