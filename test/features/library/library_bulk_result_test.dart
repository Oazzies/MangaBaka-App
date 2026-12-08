import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_result.dart';

void main() {
  ApiException api(int status) =>
      ApiException(message: 'x', statusCode: status);

  test('full success has no problem', () {
    expect(const LibraryBulkResult(total: 3, succeeded: 3).problemKey, isNull);
  });

  test('a moved count says the library changed', () {
    final result = LibraryBulkResult(
      total: 3,
      succeeded: 0,
      error: api(409),
      conflict: true,
    );
    expect(result.problemKey, 'bulk_error_library_changed');
  });

  test('some chunks through is partial, whatever failed the rest', () {
    final result = LibraryBulkResult(
      total: 300,
      succeeded: 200,
      error: api(409),
      conflict: true,
    );
    expect(result.problemKey, 'bulk_partial');
    expect(result.failed, 100);
  });

  test('a refused change and other failures', () {
    expect(
      LibraryBulkResult(total: 1, succeeded: 0, error: api(400)).problemKey,
      'bulk_error_rejected',
    );
    expect(
      LibraryBulkResult(
        total: 1,
        succeeded: 0,
        error: SessionExpiredException(),
      ).problemKey,
      'error_session_expired',
    );
  });

  test('a refusal reads the server code before falling back', () {
    LibraryBulkResult refused(String? code) => LibraryBulkResult(
      total: 1,
      succeeded: 0,
      error: ApiException(message: 'x', statusCode: 400, code: code),
    );
    expect(refused('rate_limited').problemKey, 'error_rate_limited');
    expect(refused(null).problemKey, 'bulk_error_rejected');
    expect(refused('REQUEST_FAILED').problemKey, 'bulk_error_rejected');
  });
}
