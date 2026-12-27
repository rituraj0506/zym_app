import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../network/app_error.dart';
import '../network/dio_client.dart';
import '../network/retry.dart';
import '../owner/models/member_import.dart';

/// Many members at once from the owner's Excel or CSV file.
class MemberImportApiService {
  static Future<Uint8List> template() async {
    final response = await DioClient.dio.get(
      '/members/import/template',
      options: Options(responseType: ResponseType.bytes),
    );
    // 4xx: the bytes are an error text, not a file.
    if (response.statusCode != 200) {
      throw const AppError('Could not get the template. Please try again.');
    }
    return Uint8List.fromList(List<int>.from(response.data));
  }

  /// What would happen with each row; saves nothing.
  static Future<List<ImportRow>> check(Uint8List bytes, String fileName) async {
    final data = await _send('/members/import/check', bytes, fileName, repeat: true);
    return [for (final r in data['rows'] as List? ?? const []) ImportRow.fromJson(r as Map)];
  }

  /// Adds the ready rows. Sending the same file twice adds nobody twice.
  static Future<ImportResult> run(Uint8List bytes, String fileName) async {
    final data = await _send('/members/import', bytes, fileName, repeat: false);
    int n(String key) => (data[key] as num?)?.toInt() ?? 0;
    return (added: n('added'), already: n('already'), problem: n('problem'));
  }

  static Future<Map> _send(String path, Uint8List bytes, String fileName, {required bool repeat}) async {
    final response = await DioClient.dio.post(
      path,
      data: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: fileName)}),
      options: Options(extra: repeat ? {...RetryInterceptor.safeToRepeat} : null),
    );
    final body = response.data;
    if (body['success'] != true || body['data'] is! Map) throw AppError.from(body['message']);
    return body['data'] as Map;
  }
}
