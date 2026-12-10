import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/receipt_pdf.dart';
import '../../../data/models/business_models.dart';
import '../../../data/models/sale_models.dart';
import '../../../di/injection.dart';
import '../../../domain/repositories/sale_repository.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/business/business_bloc.dart';
import '../../blocs/sale/sale_bloc.dart';
import '../../blocs/sale/sale_state.dart';
import '../../widgets/aduinola/app_page.dart';
import '../../widgets/aduinola/ui.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_view.dart';
import '../../widgets/loading_indicator.dart';
import '../../widgets/money_text.dart';

/// "PARTIALLY_PAID" -> "Partially paid".
String _humanizeStatus(String status) {
  final s = status.replaceAll('_', ' ').toLowerCase();
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class SaleDetailScreen extends StatefulWidget {
  final String? saleId;
  const SaleDetailScreen({super.key, this.saleId});

  @override
  State<SaleDetailScreen> createState() => _SaleDetailScreenState();
}

class _SaleDetailScreenState extends State<SaleDetailScreen> {
  bool _busy = false;

  /// The sale as the server gave it, when memory could not answer.
  Sale? _fetched;
  bool _loading = false;
  String? _loadError;

  String? get saleId => widget.saleId;

  @override
  void initState() {
    super.initState();
    // Ask the server on the way in unless the sale is already here in full. The
    // screen used to depend entirely on a list loaded by another screen, which is
    // why a sale that plainly exists could report itself missing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final inMemory = _find(context.read<SaleBloc>().state);
      if (inMemory == null || inMemory.items.isEmpty) _load();
    });
  }

  Future<void> _load() async {
    final id = saleId;
    if (id == null || _loading) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final sale = await sl<SaleRepository>().getSaleById(id);
      if (!mounted) return;
      setState(() {
        _fetched = sale;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.toString();
      });
    }
  }

  Future<Uint8List> _buildPdfBytes(Sale sale) async {
    final businessState = context.read<BusinessBloc>().state;
    final authState = context.read<AuthBloc>().state;
    final business = businessState.selected;

    final branchId = authState.branchId;
    Branch? branch;
    if (business != null && branchId != null) {
      for (final b in business.branches) {
        if (b.id == branchId) {
          branch = b;
          break;
        }
      }
    }

    final user = authState.user;
    final cashierName = user != null
        ? ('${user.firstName} ${user.lastName}'.trim().isEmpty
              ? user.email
              : '${user.firstName} ${user.lastName}'.trim())
        : null;

    return buildReceiptPdf(
      sale,
      businessName: business?.name,
      branchName: branch?.name,
      businessAddress: business?.address,
      businessPhone: business?.phone,
      tinNumber: business?.tinNumber,
      cashierName: cashierName,
      customerName: sale.customerName,
    );
  }

  Future<void> _onPrint(Sale sale) async {
    setState(() => _busy = true);
    try {
      await Printing.layoutPdf(
        onLayout: (format) async => _buildPdfBytes(sale),
        name: 'receipt-${sale.saleNumber ?? sale.id ?? 'sale'}',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Print failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onShare(Sale sale) async {
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdfBytes(sale);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'receipt-${sale.saleNumber ?? sale.id ?? 'sale'}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Share failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The sale this screen was opened for, and only that one.
  ///
  /// This used to fall back to `state.lastSale` when the id matched nothing,
  /// which could draw another sale's lines under this sale's header — a worse
  /// outcome than saying nothing, on a screen people reprint receipts from.
  Sale? _find(SaleState state) {
    final id = saleId;
    if (id == null) return null;
    for (final s in state.recent) {
      if (s.id == id || s.saleNumber == id) return s;
    }
    final last = state.lastSale;
    if (last != null && (last.id == id || last.saleNumber == id)) return last;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Sale Detail',
      padBody: false,
      body: BlocBuilder<SaleBloc, SaleState>(
        builder: (context, state) {
          final inMemory = _find(state);
          final sale = (inMemory != null && inMemory.items.isNotEmpty)
              ? inMemory
              : (_fetched ?? inMemory);

          if (sale == null || sale.items.isEmpty) {
            if (_loading) return const LoadingIndicator();
            if (_loadError != null) {
              return ErrorView(
                icon: Icons.receipt_long_outlined,
                message: 'Could not open this sale. $_loadError',
                onRetry: _load,
              );
            }
            // Only now is it actually missing: the server was asked and had none.
            return const EmptyState(
              title: 'Sale not found',
              icon: Icons.receipt_long_outlined,
            );
          }

          return ListView(
            padding: AppPage.insets(context),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sale.saleNumber ?? '#${sale.id ?? ''}',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(sale.customerName ?? 'Cash Sale'),
                            if (sale.createdAt != null)
                              Text(
                                Formatters.dateTime(sale.createdAt!),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      StatusPill(
                        _humanizeStatus(sale.status),
                        tone: StatusPill.toneFor(sale.status),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      for (final i in sale.items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${i.productName} × ${Formatters.quantity(i.quantity)}',
                                ),
                              ),
                              MoneyText(i.totalPrice),
                            ],
                          ),
                        ),
                      const Divider(),
                      _row('Subtotal', sale.subtotal),
                      _row('Tax', sale.taxAmount),
                      if (sale.discountAmount > 0)
                        _row('Discount', -sale.discountAmount),
                      _row('Total', sale.totalAmount, emphasize: true),
                      const SizedBox(height: 6),
                      _row('Paid', sale.paidAmount),
                      _row('Change', sale.changeAmount),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _onPrint(sale),
                      icon: _busy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.print_outlined),
                      label: const Text('Print'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _onShare(sale),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Share'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: sale.id != null
                          ? () =>
                                context.push('/sales/return?saleId=${sale.id}')
                          : null,
                      icon: const Icon(Icons.undo),
                      label: const Text('Refund'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String label, double amount, {bool emphasize = false}) {
    final style = emphasize
        ? const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          MoneyText(amount, style: style),
        ],
      ),
    );
  }
}
