import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/error_message.dart';
import '../../../core/network/network_info.dart';
import '../../../data/models/sale_models.dart';
import '../../../domain/repositories/sale_repository.dart';
import 'sale_event.dart';
import 'sale_state.dart';

class SaleBloc extends Bloc<SaleEvent, SaleState> {
  final SaleRepository _repository;
  final NetworkInfo _networkInfo;

  SaleBloc(this._repository, this._networkInfo) : super(const SaleState()) {
    on<SaleCheckoutRequested>(_onCheckout);
    on<SaleReceiptRequested>(_onReceiptRequested);
    on<SaleRecentLoadRequested>(_onRecentRequested);
    on<SaleRecentMoreRequested>(_onRecentMoreRequested);
    on<SaleReturnRequested>(_onReturnRequested);
    on<SaleCleared>(_onCleared);
    on<SaleContextChanged>(_onContextChanged);
  }

  Future<void> _onCheckout(
    SaleCheckoutRequested event,
    Emitter<SaleState> emit,
  ) async {
    emit(state.copyWith(status: SaleStatus.processing, clearError: true));
    final isOnline = _networkInfo.isConnected;
    try {
      final completed = await _repository.completeSale(event.sale);
      emit(
        state.copyWith(
          status: isOnline ? SaleStatus.completed : SaleStatus.queuedOffline,
          lastSale: completed,
        ),
      );
    } catch (e) {
      // If offline / remote failed but repo queued it, still mark queued
      emit(
        state.copyWith(
          status: isOnline ? SaleStatus.error : SaleStatus.queuedOffline,
          lastSale: event.sale,
          errorMessage: isOnline ? humanizeError(e) : null,
        ),
      );
    }
  }

  Future<void> _onReceiptRequested(
    SaleReceiptRequested event,
    Emitter<SaleState> emit,
  ) async {
    try {
      final receipt = await _repository.getReceipt(event.saleId);
      emit(state.copyWith(receipt: receipt));
    } catch (e) {
      emit(state.copyWith(errorMessage: humanizeError(e)));
    }
  }

  Future<void> _onRecentRequested(
    SaleRecentLoadRequested event,
    Emitter<SaleState> emit,
  ) async {
    emit(state.copyWith(status: SaleStatus.loadingRecent, clearError: true));
    try {
      final pending = await _repository.getPendingSales();
      List<Sale> recent = const [];
      if (_networkInfo.isConnected) {
        recent = await _repository.getRecentSales(size: _recentPageSize);
      }
      emit(
        state.copyWith(
          status: SaleStatus.loadedRecent,
          pending: pending,
          recent: recent,
          recentPage: 0,
          // A full page means there is probably another. The endpoint returns
          // a list with no total, so one empty request at the end is the cost
          // of not inventing a count.
          recentHasMore: recent.length == _recentPageSize,
          loadingMoreRecent: false,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: SaleStatus.error,
          errorMessage: humanizeError(e),
        ),
      );
    }
  }

  /// How many sales a page carries. Small enough to reach a shop quickly on a
  /// slow connection, large enough to fill a desktop screen.
  static const int _recentPageSize = 50;

  Future<void> _onRecentMoreRequested(
    SaleRecentMoreRequested event,
    Emitter<SaleState> emit,
  ) async {
    if (!state.recentHasMore ||
        state.loadingMoreRecent ||
        state.status == SaleStatus.loadingRecent) {
      return;
    }
    // Older sales live on the server; offline there is nothing to page to.
    if (!_networkInfo.isConnected) {
      emit(state.copyWith(recentHasMore: false));
      return;
    }
    emit(state.copyWith(loadingMoreRecent: true, clearError: true));
    final nextPage = state.recentPage + 1;
    try {
      final more = await _repository.getRecentSales(
        page: nextPage,
        size: _recentPageSize,
      );
      // A refresh may have landed while this was in flight; its page 0 is the
      // truth, so this reply is dropped rather than appended to it.
      if (state.recentPage != nextPage - 1) {
        emit(state.copyWith(loadingMoreRecent: false));
        return;
      }
      emit(
        state.copyWith(
          recent: [...state.recent, ...more],
          recentPage: nextPage,
          recentHasMore: more.length == _recentPageSize,
          loadingMoreRecent: false,
        ),
      );
    } catch (e) {
      // The list it already has stays on screen: a failed page is not a
      // failed screen.
      emit(
        state.copyWith(
          loadingMoreRecent: false,
          errorMessage: humanizeError(e),
        ),
      );
    }
  }

  Future<void> _onReturnRequested(
    SaleReturnRequested event,
    Emitter<SaleState> emit,
  ) async {
    emit(state.copyWith(status: SaleStatus.returning, clearError: true));
    try {
      final result = await _repository.processReturn(
        saleId: event.saleId,
        returnItems: event.returnItems,
        reason: event.reason,
      );
      emit(state.copyWith(status: SaleStatus.returned, lastSale: result));
    } catch (e) {
      emit(
        state.copyWith(
          status: SaleStatus.error,
          errorMessage: humanizeError(e),
        ),
      );
    }
  }

  /// Everything, not just the cart: a list of another business's sales is worse
  /// than no list.
  void _onContextChanged(SaleContextChanged event, Emitter<SaleState> emit) {
    emit(const SaleState());
  }

  void _onCleared(SaleCleared event, Emitter<SaleState> emit) {
    emit(
      state.copyWith(
        status: SaleStatus.initial,
        clearLast: true,
        clearError: true,
      ),
    );
  }
}
