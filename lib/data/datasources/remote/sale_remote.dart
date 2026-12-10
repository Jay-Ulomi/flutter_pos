import 'package:dio/dio.dart';
import '../../../core/network/api_response.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../../models/sale_models.dart';

class SaleRemoteDataSource {
  final ApiClient _apiClient;

  SaleRemoteDataSource(this._apiClient);

  Future<Sale> completeSale(Sale sale) async {
    try {
      final response = await _apiClient.dio.post(
        ApiConstants.sales,
        data: sale.toJson(),
      );
      return Sale.fromJson(response.data);
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data?['message'] ?? 'Failed to complete sale',
        statusCode: e.response?.statusCode,
      );
    }
  }

  /// Prices a cart on the server without saving it. A 400 carries a readable
  /// reason (e.g. an invalid or expired coupon).
  Future<SalePreview> preview(Map<String, dynamic> body) async {
    try {
      final response = await _apiClient.dio.post(ApiConstants.salesPreview, data: body);
      return SalePreview.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data?['message'] ?? 'Could not price the sale',
        statusCode: e.response?.statusCode,
      );
    }
  }

  /// One sale, with its lines, from the server.
  ///
  /// The detail screen used to read whatever happened to be in memory, so a sale
  /// the server knows perfectly well read as "Sale not found" whenever that list
  /// had not been loaded, had moved on, or did not reach back far enough.
  Future<Sale> getSaleById(String id) async {
    try {
      final response = await _apiClient.dio.get('${ApiConstants.sales}/$id');
      return Sale.fromJson(response.data);
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data?['message'] ?? 'Sale not found',
        statusCode: e.response?.statusCode,
      );
    }
  }

  Future<Sale> getSaleByNumber(String saleNumber) async {
    try {
      final response = await _apiClient.dio.get(
        '${ApiConstants.sales}/by-number/$saleNumber',
      );
      return Sale.fromJson(response.data);
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data?['message'] ?? 'Sale not found',
        statusCode: e.response?.statusCode,
      );
    }
  }

  Future<Sale> processReturn({
    required String saleId,
    required List<Map<String, dynamic>> returnItems,
    required String reason,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiConstants.returns,
        data: {'saleId': saleId, 'items': returnItems, 'reason': reason},
      );
      return Sale.fromJson(response.data);
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data?['message'] ?? 'Failed to process return',
        statusCode: e.response?.statusCode,
      );
    }
  }

  Future<Receipt> getReceipt(String saleId) async {
    try {
      final response = await _apiClient.dio.get(
        '${ApiConstants.sales}/$saleId/receipt',
      );
      return Receipt.fromJson(response.data);
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data?['message'] ?? 'Failed to get receipt',
        statusCode: e.response?.statusCode,
      );
    }
  }

  Future<List<Sale>> getSales({
    String status = 'COMPLETED',
    int page = 0,
    int size = 50,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        ApiConstants.sales,
        queryParameters: {
          'status': status,
          'page': page,
          'size': size,
          'sort': 'createdAt,desc',
        },
      );
      final paged = PaginatedResponse<Sale>.fromJson(
        response.data as Map<String, dynamic>,
        Sale.fromJson,
      );
      return paged.content;
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data?['message'] ?? 'Failed to load sales',
        statusCode: e.response?.statusCode,
      );
    }
  }
}
