import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/services/marxpay_service.dart';

/// Screen to display MarxPay payment page in WebView
class MarxPayPaymentScreen extends StatefulWidget {
  final Invoice invoice;
  final String paymentUrl;

  const MarxPayPaymentScreen({
    super.key,
    required this.invoice,
    required this.paymentUrl,
  });

  @override
  State<MarxPayPaymentScreen> createState() => _MarxPayPaymentScreenState();
}

class _MarxPayPaymentScreenState extends State<MarxPayPaymentScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initializeWebView();
  }

  void _initializeWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            print('MarxPay: Page started loading: $url');
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (String url) {
            print('MarxPay: Page finished loading: $url');
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (WebResourceError error) {
            print('MarxPay: Web resource error: ${error.description}');
          },
          onNavigationRequest: (NavigationRequest request) {
            final url = request.url;
            print('MarxPay: Navigation request to: $url');

            // Check for return URL callback
            if (url.contains('machantaxi.com/marxpay-callback') ||
                url.contains('payment-result.html')) {
              print('MarxPay: Callback detected. Analyzing parameters...');

              final uri = Uri.parse(url);
              final params = uri.queryParameters;
              print('MarxPay: Callback Parameters: $params');

              final trId = params['trId'] ?? params['tr_id'];
              final merchantRID =
                  params['merchantRID'] ?? params['merchant_rid'];

              // If we have both IDs, we should attempt confirmation regardless of the status param,
              // as Marx IPG requires the PUT call to actually capture the money.
              // Note: the new PHP script will also try to do this, but if the user is in-app,
              // we can do it directly to be safe and avoid relying on the WebView redirect rendering.
              if (trId != null && merchantRID != null) {
                print(
                  'MarxPay: Extract trId: $trId, merchantRID: $merchantRID',
                );
                _performConfirmation(trId, merchantRID);
                return NavigationDecision.prevent;
              }

              // Fallback for cases where parameters might be missing but we reached the callback
              final status = params['status']?.toUpperCase();
              final message = params['message']?.toLowerCase() ?? '';

              if (status == 'CANCELLED' ||
                  status == 'ABORTED' ||
                  status == 'DECLINED' ||
                  message.contains('cancel') ||
                  message.contains('fail') ||
                  message.contains('decline')) {
                print('MarxPay: Payment confirmed FAILURE/CANCEL');
                _handlePaymentResult(false);
                return NavigationDecision.prevent;
              }

              print(
                'MarxPay: Callback reached but parameters missing. Closing without success.',
              );
              _handlePaymentResult(false);
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.paymentUrl));
    print('DEBUG_LOG: WEBVIEW_INIT');
    print('DEBUG_LOG: LOAING_URL: ${widget.paymentUrl}');
    // We can't easily check SharedPreferences here without async,
    // but the URL itself tells us the environment.
    final isProd = widget.paymentUrl.contains('marx.lk');
    print('DEBUG_LOG: ENVIRONMENT: ${isProd ? "PRODUCTION" : "SANDBOX"}');
  }

  Future<void> _performConfirmation(String trId, String merchantRID) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final success = await MarxPayService().confirmTransaction(
        trId: trId,
        merchantRID: merchantRID,
      );

      if (mounted) {
        _handlePaymentResult(success);
      }
    } catch (e) {
      print('MarxPay: Confirmation Error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Failed to confirm payment: $e';
        });
      }
    }
  }

  void _handlePaymentResult(dynamic result) {
    if (mounted) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MarxPay Payment'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading) const Center(child: CircularProgressIndicator()),
          if (_error != null)
            Center(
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
                    const Text(
                      'Error loading payment page',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
