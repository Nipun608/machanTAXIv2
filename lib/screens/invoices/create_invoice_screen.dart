import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taxiapp/models/customer_model.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/invoice_provider.dart';
import 'package:taxiapp/screens/invoices/invoice_pdf_viewer_screen.dart';
import 'package:taxiapp/utils/constants.dart';
import 'package:taxiapp/utils/theme.dart';

/// Comprehensive invoice creation screen
class CreateInvoiceScreen extends StatefulWidget {
  final Customer customer;
  final Invoice? invoice;

  const CreateInvoiceScreen({super.key, required this.customer, this.invoice});

  @override
  State<CreateInvoiceScreen> createState() => _CreateInvoiceScreenState();
}

class _CreateInvoiceScreenState extends State<CreateInvoiceScreen> {
  final _formKey = GlobalKey<FormState>();

  DateTime _invoiceDate = DateTime.now();
  DateTime? _dueDate;
  final _billingAddressController = TextEditingController();

  // For adding items
  final _descriptionController = TextEditingController();
  // Quantity is always 1, so no controller needed
  final _unitPriceController = TextEditingController();

  // For invoice note
  final _noteController = TextEditingController();

  // For manual payment link (iPay)
  final _paymentLinkController = TextEditingController();

  bool _isOnePayAvailable = false;
  bool _isMarxPayAvailable = false;
  // bool _isIPayAvailable = false;

  @override
  void initState() {
    super.initState();
    _checkPaymentGateways();

    if (widget.invoice != null) {
      // Edit Mode
      _invoiceDate = widget.invoice!.date;
      _dueDate = widget.invoice!.dueDate;
      _billingAddressController.text = widget.invoice!.billingAddress ?? '';
      _noteController.text = widget.invoice!.note ?? '';
      // If editing existing invoice, pre-fill link if available
      _paymentLinkController.text = widget.invoice!.paymentLink ?? '';

      // Populate provider
      Future.microtask(() {
        Provider.of<InvoiceProvider>(
          context,
          listen: false,
        ).populateCurrentInvoice(widget.invoice!);
      });
    } else {
      // Create Mode
      _dueDate = DateTime.now();
      // Clear any previous invoice data
      Future.microtask(() {
        Provider.of<InvoiceProvider>(
          context,
          listen: false,
        ).clearCurrentInvoice();
      });
    }
  }

  @override
  void dispose() {
    _billingAddressController.dispose();
    _descriptionController.dispose();
    _unitPriceController.dispose();
    _noteController.dispose();
    _paymentLinkController.dispose();
    super.dispose();
  }

  void _addItem() {
    if (_descriptionController.text.trim().isEmpty ||
        _unitPriceController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please all fill item fields'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final unitPrice = double.tryParse(_unitPriceController.text);
    // Quantity validation removed as it is always 1

    if (unitPrice == null || unitPrice <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid unit price'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final invoiceProvider = Provider.of<InvoiceProvider>(
      context,
      listen: false,
    );
    final item = invoiceProvider.createNewItem(
      description: _descriptionController.text.trim(),
      quantity: 1, // Hardcoded to 1 as per requirements
      unitPrice: unitPrice,
    );

    invoiceProvider.addInvoiceItem(item);

    // Clear fields
    _descriptionController.clear();
    _unitPriceController.clear();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Item added'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 1),
      ),
    );
  }

  Future<void> _checkPaymentGateways() async {
    final prefs = await SharedPreferences.getInstance();

    final onePayId = prefs.getString('onepay_app_id');
    final marxPayKey = prefs.getString('marxpay_api_key');
    // final iPayToken = prefs.getString('ipay_integration_token');

    if (mounted) {
      setState(() {
        _isOnePayAvailable = onePayId != null && onePayId.isNotEmpty;
        _isMarxPayAvailable = marxPayKey != null && marxPayKey.isNotEmpty;
        // _isIPayAvailable = iPayToken != null && iPayToken.isNotEmpty;
      });

      // Auto-select available gateway if current selection is unavailable
      final invoiceProvider = Provider.of<InvoiceProvider>(
        context,
        listen: false,
      );
      if (!_isOnePayAvailable &&
          invoiceProvider.selectedPaymentGateway == 'OnePay' &&
          _isMarxPayAvailable) {
        invoiceProvider.setSelectedPaymentGateway('MarxPay');
      } else if (!_isMarxPayAvailable &&
          invoiceProvider.selectedPaymentGateway == 'MarxPay' &&
          _isOnePayAvailable) {
        invoiceProvider.setSelectedPaymentGateway('OnePay');
      }
      /*
      if (!_isOnePayAvailable &&
          invoiceProvider.selectedPaymentGateway == 'OnePay' &&
          _isIPayAvailable) {
        invoiceProvider.setSelectedPaymentGateway('IPay');
      } else if (!_isIPayAvailable &&
          invoiceProvider.selectedPaymentGateway == 'IPay' &&
          _isOnePayAvailable) {
        invoiceProvider.setSelectedPaymentGateway('OnePay');
      }
      */
    }
  }

  Future<void> _createInvoice() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final invoiceProvider = Provider.of<InvoiceProvider>(
      context,
      listen: false,
    );

    if (authProvider.userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('User not authenticated'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (invoiceProvider.currentInvoiceItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one item'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    Invoice? resultInvoice;

    if (widget.invoice != null) {
      // Update existing invoice
      resultInvoice = await invoiceProvider.updateInvoice(
        originalInvoice: widget.invoice!,
        date: _invoiceDate,
        dueDate: _dueDate,
        billingAddress: _billingAddressController.text.trim().isNotEmpty
            ? _billingAddressController.text.trim()
            : null,
        note: _noteController.text.trim(),
        paymentGateway: invoiceProvider.selectedPaymentGateway,
        // For OnePay/MarxPay, pass null to force regeneration.
        paymentLink: null,
        /*
        paymentLink:
            invoiceProvider.selectedPaymentGateway == 'IPay' &&
                _paymentLinkController.text.trim().isNotEmpty
            ? _paymentLinkController.text.trim()
            : null,
        */
      );
    } else {
      // Create new invoice
      resultInvoice = await invoiceProvider.createInvoice(
        customerId: widget.customer.id,
        customerName: widget.customer.name,
        customerEmail: widget.customer.email,
        customerPhone: widget.customer.contactNumber,
        userId: authProvider.userId!,
        date: _invoiceDate,
        dueDate: _dueDate,
        billingAddress: _billingAddressController.text.trim().isNotEmpty
            ? _billingAddressController.text.trim()
            : null,
        note: _noteController.text.trim(),
        paymentGateway: invoiceProvider.selectedPaymentGateway,
        // Manual link logic commented out
        paymentLink: null,
        /*
        // Only pass manual link if iPay
        paymentLink:
            invoiceProvider.selectedPaymentGateway == 'IPay' &&
                _paymentLinkController.text.trim().isNotEmpty
            ? _paymentLinkController.text.trim()
            : null,
        */
      );
    }

    if (!mounted) return;

    if (resultInvoice != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.invoice != null
                ? 'Invoice updated successfully'
                : 'Invoice created successfully',
          ),
          backgroundColor: Colors.green,
        ),
      );

      // Navigate to PDF viewer
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => InvoicePdfViewerScreen(invoice: resultInvoice!),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            invoiceProvider.errorMessage ??
                (widget.invoice != null
                    ? 'Failed to update invoice'
                    : 'Failed to create invoice'),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.invoice != null ? 'Edit Invoice' : 'Create Invoice'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Customer Info Card
                Card(
                  color: AppTheme.primaryLight.withOpacity(0.1),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bill To',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.customer.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          widget.customer.email,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Invoice Info Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Invoice Information',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),

                        // Invoice Date
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.calendar_today),
                          title: const Text('Invoice Date'),
                          subtitle: Text(
                            '${_invoiceDate.year}-${_invoiceDate.month.toString().padLeft(2, '0')}-${_invoiceDate.day.toString().padLeft(2, '0')}',
                          ),
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: _invoiceDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                            );
                            if (date != null) {
                              setState(() => _invoiceDate = date);
                            }
                          },
                        ),

                        // Due Date
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.event),
                          title: const Text('Due Date'),
                          subtitle: Text(
                            _dueDate != null
                                ? '${_dueDate!.year}-${_dueDate!.month.toString().padLeft(2, '0')}-${_dueDate!.day.toString().padLeft(2, '0')}'
                                : 'Select Date',
                          ),
                          trailing: _dueDate != null
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () =>
                                      setState(() => _dueDate = null),
                                )
                              : null,
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate:
                                  _dueDate ??
                                  _invoiceDate.add(const Duration(days: 30)),
                              firstDate: _invoiceDate,
                              lastDate: DateTime(2100),
                            );
                            if (date != null) {
                              setState(() => _dueDate = date);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Billing Address Card (Optional)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Billing Address (Optional)',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _billingAddressController,
                          decoration: const InputDecoration(
                            hintText: 'Enter billing address',
                          ),
                          maxLines: 3,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Items Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Items',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),

                        // Add Item Section
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: _descriptionController,
                                decoration: const InputDecoration(
                                  labelText: 'Description',
                                  filled: true,
                                  fillColor: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _unitPriceController,
                                      decoration: const InputDecoration(
                                        labelText: 'Price',
                                        filled: true,
                                        fillColor: Colors.white,
                                      ),
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: _addItem,
                                icon: const Icon(Icons.add),
                                label: const Text('Add Item'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Items List
                        Consumer<InvoiceProvider>(
                          builder: (context, invoiceProvider, child) {
                            if (invoiceProvider.currentInvoiceItems.isEmpty) {
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(
                                    'No items added yet',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                                ),
                              );
                            }

                            return Column(
                              children: invoiceProvider.currentInvoiceItems.map((
                                item,
                              ) {
                                final symbol =
                                    AppConstants.currencySymbols[invoiceProvider
                                        .selectedCurrency] ??
                                    '';
                                return Card(
                                  color: Colors.white,
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(item.description),
                                    subtitle: Text(
                                      'Qty: ${item.quantity} × $symbol${item.unitPrice.toStringAsFixed(2)}',
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '$symbol${item.total.toStringAsFixed(2)}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete,
                                            color: Colors.red,
                                          ),
                                          onPressed: () {
                                            invoiceProvider.removeInvoiceItem(
                                              item.id,
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Note Field (Professional Style)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Note (Optional)',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[700],
                            ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _noteController,
                        decoration: InputDecoration(
                          hintText: 'Add a note or special instructions...',
                          filled: true,
                          fillColor: AppTheme.surfaceColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: Colors.grey.withOpacity(0.2),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: Colors.grey.withOpacity(0.2),
                            ),
                          ),
                          contentPadding: const EdgeInsets.all(12),
                        ),
                        maxLines: 3,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Summary Card
                Consumer<InvoiceProvider>(
                  builder: (context, invoiceProvider, child) {
                    return Card(
                      color: AppTheme.primaryColor,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Currency',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(color: Colors.white),
                            ),
                            const SizedBox(height: 12),

                            // Currency Selector
                            Row(
                              children: AppConstants.currencies.map((currency) {
                                final isSelected =
                                    invoiceProvider.selectedCurrency ==
                                    currency;
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ElevatedButton(
                                      onPressed: () {
                                        invoiceProvider.setSelectedCurrency(
                                          currency,
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isSelected
                                            ? Colors.white
                                            : AppTheme.currencyUnselected,
                                        foregroundColor: isSelected
                                            ? AppTheme.primaryColor
                                            : AppTheme.textSecondary,
                                      ),
                                      child: Text(currency),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),

                            // Subtotal
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'SUBTOTAL',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                const SizedBox(width: 16),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      invoiceProvider.formattedSubtotal,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Manual Payment Link Input Commented out (Previously for iPay)
                            /*
                            if (invoiceProvider.selectedPaymentGateway ==
                                'IPay')
                              Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Manual Payment Link (Optional)',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            controller: _paymentLinkController,
                                            decoration: InputDecoration(
                                              hintText: 'Paste iPay link here',
                                              filled: true,
                                              fillColor: Colors.white,
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                borderSide: BorderSide.none,
                                              ),
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 12,
                                                  ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        ElevatedButton.icon(
                                          onPressed: () async {
                                            final data =
                                                await Clipboard.getData(
                                                  Clipboard.kTextPlain,
                                                );
                                            if (data?.text != null) {
                                              setState(() {
                                                _paymentLinkController.text =
                                                    data!.text!;
                                              });
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text('Link pasted'),
                                                  duration: Duration(
                                                    seconds: 1,
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                          icon: const Icon(Icons.paste),
                                          label: const Text('Paste'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.white,
                                            foregroundColor:
                                                AppTheme.primaryColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'If provided, this link will be used instead of auto-generating one.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: Colors.white.withOpacity(
                                              0.8,
                                            ),
                                            fontSize: 10,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            */
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),

                // Payment Method Selector
                Consumer<InvoiceProvider>(
                  builder: (context, invoiceProvider, child) {
                    return Card(
                      color: AppTheme.primaryColor,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Payment Method',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(color: Colors.white),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                // OnePay Option
                                Expanded(
                                  flex: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: SizedBox(
                                      height: 48, // Fixed height for uniformity
                                      child: ElevatedButton(
                                        onPressed: _isOnePayAvailable
                                            ? () {
                                                invoiceProvider
                                                    .setSelectedPaymentGateway(
                                                      'OnePay',
                                                    );
                                              }
                                            : null,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'OnePay'
                                              ? Colors.white
                                              : Colors.grey.withOpacity(0.5),
                                          foregroundColor:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'OnePay'
                                              ? AppTheme.primaryColor
                                              : Colors.grey[400],
                                          disabledBackgroundColor: Colors.grey
                                              .withOpacity(0.3),
                                          disabledForegroundColor: Colors.grey,
                                          elevation:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'OnePay'
                                              ? 2
                                              : 0,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 8,
                                          ),
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            'OnePay',
                                            style: TextStyle(
                                              fontWeight:
                                                  invoiceProvider
                                                          .selectedPaymentGateway ==
                                                      'OnePay'
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                // MarxPay Option
                                Expanded(
                                  flex: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: SizedBox(
                                      height: 48, // Fixed height for uniformity
                                      child: ElevatedButton(
                                        onPressed: _isMarxPayAvailable
                                            ? () {
                                                invoiceProvider
                                                    .setSelectedPaymentGateway(
                                                      'MarxPay',
                                                    );
                                              }
                                            : null,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'MarxPay'
                                              ? Colors.white
                                              : Colors.grey.withOpacity(0.5),
                                          foregroundColor:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'MarxPay'
                                              ? AppTheme.primaryColor
                                              : Colors.grey[400],
                                          disabledBackgroundColor: Colors.grey
                                              .withOpacity(0.3),
                                          disabledForegroundColor: Colors.grey,
                                          elevation:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'MarxPay'
                                              ? 2
                                              : 0,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 8,
                                          ),
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            'MarxPay',
                                            style: TextStyle(
                                              fontWeight:
                                                  invoiceProvider
                                                          .selectedPaymentGateway ==
                                                      'MarxPay'
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                /*
                                // IPay Option
                                Expanded(
                                  flex: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: SizedBox(
                                      height: 48, // Fixed height for uniformity
                                      child: ElevatedButton(
                                        onPressed: _isIPayAvailable
                                            ? () {
                                                invoiceProvider
                                                    .setSelectedPaymentGateway(
                                                      'IPay',
                                                    );
                                              }
                                            : null,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'IPay'
                                              ? Colors.white
                                              : Colors.grey.withOpacity(0.5),
                                          foregroundColor:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'IPay'
                                              ? AppTheme.primaryColor
                                              : Colors.grey[400],
                                          disabledBackgroundColor: Colors.grey
                                              .withOpacity(0.3),
                                          disabledForegroundColor: Colors.grey,
                                          elevation:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'IPay'
                                              ? 2
                                              : 0,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 8,
                                          ),
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            'IPay',
                                            style: TextStyle(
                                              fontWeight:
                                                  invoiceProvider
                                                          .selectedPaymentGateway ==
                                                      'IPay'
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                */
                                // HNB Option
                                Expanded(
                                  flex: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: SizedBox(
                                      height: 48, // Fixed height for uniformity
                                      child: ElevatedButton(
                                        onPressed: () {
                                          invoiceProvider
                                              .setSelectedPaymentGateway('HNB');
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'HNB'
                                              ? Colors.white
                                              : Colors.grey.withOpacity(0.5),
                                          foregroundColor:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'HNB'
                                              ? AppTheme.primaryColor
                                              : Colors.grey[400],
                                          elevation:
                                              invoiceProvider
                                                      .selectedPaymentGateway ==
                                                  'HNB'
                                              ? 2
                                              : 0,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 8,
                                          ),
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            'HNB',
                                            style: TextStyle(
                                              fontWeight:
                                                  invoiceProvider
                                                          .selectedPaymentGateway ==
                                                      'HNB'
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),

                // Create Invoice Button
                Consumer<InvoiceProvider>(
                  builder: (context, invoiceProvider, child) {
                    return ElevatedButton(
                      onPressed: invoiceProvider.isLoading
                          ? null
                          : _createInvoice,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentColor,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: invoiceProvider.isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Text(
                              widget.invoice != null
                                  ? 'UPDATE INVOICE'
                                  : 'CREATE INVOICE',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],
            ),
          ), // Form
        ), // SingleChildScrollView
      ),
    ); // SafeArea, Scaffold
  }
}
