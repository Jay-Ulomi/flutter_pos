import 'package:equatable/equatable.dart';

import '../../../data/models/sale_models.dart';
import '../../../data/models/sync_models.dart';

enum SaleStatus {
  initial,
  processing,
  completed,
  queuedOffline,
  loadingRecent,
  loadedRecent,
  returning,
  returned,
  error,
}

class SaleState extends Equatable {
  final SaleStatus status;
  final Sale? lastSale;
  final Receipt? receipt;
  final List<Sale> recent;
  final List<PendingSale> pending;
  final String? errorMessage;

  /// The last page of recent sales that arrived.
  final int recentPage;

  /// Whether the server may still have older sales. Inferred from a full page
  /// coming back: the endpoint returns a list, not a total.
  final bool recentHasMore;

  /// A page is on its way. Kept apart from [SaleStatus.loadingRecent], which
  /// replaces the screen with a spinner; this one only adds a row.
  final bool loadingMoreRecent;

  const SaleState({
    this.status = SaleStatus.initial,
    this.lastSale,
    this.receipt,
    this.recent = const [],
    this.pending = const [],
    this.errorMessage,
    this.recentPage = 0,
    this.recentHasMore = false,
    this.loadingMoreRecent = false,
  });

  SaleState copyWith({
    SaleStatus? status,
    Sale? lastSale,
    Receipt? receipt,
    List<Sale>? recent,
    List<PendingSale>? pending,
    String? errorMessage,
    int? recentPage,
    bool? recentHasMore,
    bool? loadingMoreRecent,
    bool clearError = false,
    bool clearLast = false,
  }) {
    return SaleState(
      status: status ?? this.status,
      lastSale: clearLast ? null : (lastSale ?? this.lastSale),
      receipt: clearLast ? null : (receipt ?? this.receipt),
      recent: recent ?? this.recent,
      pending: pending ?? this.pending,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      recentPage: recentPage ?? this.recentPage,
      recentHasMore: recentHasMore ?? this.recentHasMore,
      loadingMoreRecent: loadingMoreRecent ?? this.loadingMoreRecent,
    );
  }

  @override
  List<Object?> get props => [
    status,
    lastSale,
    receipt,
    recent,
    pending,
    errorMessage,
    recentPage,
    recentHasMore,
    loadingMoreRecent,
  ];
}
