import 'package:equatable/equatable.dart';

import '../../../data/models/sale_models.dart';

abstract class SaleEvent extends Equatable {
  const SaleEvent();
  @override
  List<Object?> get props => [];
}

class SaleCheckoutRequested extends SaleEvent {
  final Sale sale;
  const SaleCheckoutRequested(this.sale);
  @override
  List<Object?> get props => [sale];
}

class SaleReceiptRequested extends SaleEvent {
  final String saleId;
  const SaleReceiptRequested(this.saleId);
  @override
  List<Object?> get props => [saleId];
}

class SaleRecentLoadRequested extends SaleEvent {
  const SaleRecentLoadRequested();
}

/// Reached the end of the list: fetch the next page of older sales.
class SaleRecentMoreRequested extends SaleEvent {
  const SaleRecentMoreRequested();
}

class SaleReturnRequested extends SaleEvent {
  final String saleId;
  final List<Map<String, dynamic>> returnItems;
  final String reason;
  const SaleReturnRequested({
    required this.saleId,
    required this.returnItems,
    required this.reason,
  });
  @override
  List<Object?> get props => [saleId, returnItems, reason];
}

class SaleCleared extends SaleEvent {
  const SaleCleared();
}

/// The till is pointed at a different business or branch, so everything held
/// from the last one goes.
///
/// [SaleCleared] only resets the cart and the last receipt, which is right after
/// a sale finishes. It is not enough on a context switch: the recent-sales list
/// would survive, and the sales history screen would list another business's
/// sales until something reloaded it.
class SaleContextChanged extends SaleEvent {
  const SaleContextChanged();
}
