import 'package:dio/dio.dart';

import '../../network/app_error.dart';
import '../../network/dio_client.dart';

/// One payment of the member to the gym that is open.
class MyPayment {
  final String id;
  final String receiptNumber;
  final num amount;
  final String? mode;
  final String plan;
  final DateTime? paid;
  final DateTime? from;
  final DateTime? until;

  MyPayment.fromJson(Map json)
      : id = '${json['_id'] ?? ''}',
        receiptNumber = '${json['receiptNumber'] ?? ''}',
        amount = json['amount'] as num? ?? 0,
        mode = json['paymentMode'] as String?,
        plan = '${(json['plan'] as Map?)?['planName'] ?? ''}',
        paid = _date(json['paidDate']),
        from = _date(json['startDate']),
        until = _date(json['endDate']);

  static DateTime? _date(Object? v) => DateTime.tryParse('$v')?.toLocal();
}

class MyPaymentsApiService {
  static Future<List<MyPayment>> list() async {
    final body = (await DioClient.dio.get('/payment/my')).data;
    if (body['success'] != true) throw AppError.from(body['message']);
    return [for (final p in body['data'] as List? ?? const []) MyPayment.fromJson(p as Map)];
  }

  static Future<List<int>> receipt(String paymentId) async {
    final response = await DioClient.dio.get('/payment/my/receipt-pdf/$paymentId',
        options: Options(responseType: ResponseType.bytes));
    // 4xx: the bytes are an error text, not a PDF.
    if (response.statusCode != 200) {
      throw const AppError('Could not get the receipt. Please try again.');
    }
    return List<int>.from(response.data as List);
  }
}
