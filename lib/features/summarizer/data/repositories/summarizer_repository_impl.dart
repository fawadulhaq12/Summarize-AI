import 'dart:convert';
import 'dart:developer' as developer;
import 'package:dio/dio.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../../domain/repositories/summarizer_repository.dart';

class SummarizerRepositoryImpl implements SummarizerRepository {
  final DioClient _dioClient;
  SummarizerRepositoryImpl(this._dioClient);

  @override
  Future<SummaryModel> generateSummary({
    required String documentId,
    required String documentTitle,
    required SummaryType type,
    required SummaryLength length,
    SummarySourceType sourceType = SummarySourceType.document,
    String? rawText,
    StudyDifficulty difficulty = StudyDifficulty.intermediate,
    SummaryScope scope = SummaryScope.wholeDocument,
    List<int>? fileBytes,
    String? fileName,
    String? webUrl,
    List<String>? focusOptions,
    String? focus,
  }) async {
    final lengthMode = length == SummaryLength.short
        ? 'short'
        : length == SummaryLength.long
        ? 'lengthy'
        : 'medium';

    try {
      final formData = FormData();
      formData.fields.add(MapEntry('length', lengthMode));
      formData.fields.add(MapEntry('difficulty', difficulty.name));
      formData.fields.add(MapEntry('summary_type', type.name));

      if (focusOptions != null && focusOptions.isNotEmpty) {
        formData.fields.add(MapEntry('focus_areas', jsonEncode(focusOptions)));
      } else {
        formData.fields.add(const MapEntry('focus_areas', '[]'));
      }

      final List<String> focusParts = [];
      if (difficulty != StudyDifficulty.intermediate) {
        focusParts.add('${difficulty.label} level');
      }
      if (scope != SummaryScope.wholeDocument) {
        focusParts.add(scope.label);
      }
      if (focusOptions != null && focusOptions.isNotEmpty) {
        focusParts.addAll(focusOptions);
      }
      if (focus != null && focus.isNotEmpty) {
        focusParts.add(focus);
      }
      if (focusParts.isNotEmpty) {
        formData.fields.add(MapEntry('focus', focusParts.join(', ')));
      }

      if (fileBytes != null && fileBytes.isNotEmpty) {
        final name =
            fileName ??
            (documentTitle.isNotEmpty ? documentTitle : 'document.pdf');
        formData.files.add(
          MapEntry('file', MultipartFile.fromBytes(fileBytes, filename: name)),
        );
      } else if (webUrl != null && webUrl.trim().isNotEmpty) {
        formData.fields.add(MapEntry('url', webUrl.trim()));
      } else if (sourceType == SummarySourceType.document &&
          RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(documentId)) {
        formData.fields.add(MapEntry('source_document_id', documentId));
      } else if (rawText != null && rawText.trim().isNotEmpty) {
        final trimmed = rawText.trim();
        final isHttpUrl =
            (trimmed.startsWith('http://') || trimmed.startsWith('https://')) &&
            !trimmed.contains('\n') &&
            !trimmed.contains(' ');
        if (isHttpUrl) {
          formData.fields.add(MapEntry('url', trimmed));
        } else {
          formData.fields.add(MapEntry('raw_text', trimmed));
        }
      } else {
        formData.fields.add(MapEntry('source_summary_id', documentId));
      }

      developer.log(
        'Sending summarization request to ${ApiEndpoints.generateSummary} (length: $lengthMode, type: ${type.name})',
        name: 'SummarizerRepositoryImpl',
      );

      final response = await _dioClient.dio.post(
        ApiEndpoints.generateSummary,
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );

      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        final data = response.data as Map<String, dynamic>;
        final id = data['id'];
        final overview = data['overview'];
        if (id is! String ||
            id.trim().isEmpty ||
            overview is! String ||
            overview.trim().isEmpty ||
            data['key_points'] is! List) {
          throw const FormatException(
            'The server returned an incomplete summary. Please try again.',
          );
        }
        final parsed = SummaryModel.fromJson(data);
        final summary = parsed.copyWith(
          summaryType: type,
          difficulty: difficulty,
          scope: scope,
        );
        return summary;
      }
      throw Exception(
        'Server returned unexpected status code: ${response.statusCode}',
      );
    } catch (e, stack) {
      developer.log(
        'Summarizer API failed: $e',
        error: e,
        stackTrace: stack,
        name: 'SummarizerRepositoryImpl',
      );

      if (e is DioException) {
        String? serverError;
        final resData = e.response?.data;
        if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
          serverError =
              'Your session could not be verified. Sign in again and retry.';
        } else if (resData is Map && resData['detail'] is String) {
          serverError = resData['detail'] as String;
        } else if (e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.sendTimeout) {
          serverError = 'Summary generation timed out. Please try again.';
        } else if (e.response == null) {
          serverError =
              'Could not reach the summarization server. Check your connection and retry.';
        } else if (resData is String && resData.isNotEmpty) {
          serverError = resData;
        } else if (e.message != null && e.message!.isNotEmpty) {
          serverError = e.message;
        }
        throw Exception(
          serverError ??
              'AI summarization failed. Please check your document or connection.',
        );
      }

      rethrow;
    }
  }

  @override
  Future<List<SummaryModel>> getRecentSummaries() async {
    try {
      final response = await _dioClient.dio.get(
        ApiEndpoints.summaries,
        options: Options(
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
        ),
      );

      if (response.statusCode == 200 && response.data is List) {
        final list = (response.data as List)
            .map(
              (item) =>
                  SummaryModel.fromJson(Map<String, dynamic>.from(item as Map)),
            )
            .toList();
        return list;
      }
      throw const FormatException(
        'Unexpected response while loading summaries.',
      );
    } catch (e) {
      developer.log(
        'Could not fetch remote summaries',
        name: 'SummarizerRepositoryImpl',
      );
      rethrow;
    }
  }

  @override
  Future<SummaryModel?> getSummaryForDocument(String documentId) async {
    try {
      final response = await _dioClient.dio.get(
        '${ApiEndpoints.summaries}/$documentId',
      );
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        return SummaryModel.fromJson(response.data as Map<String, dynamic>);
      }
      throw const FormatException(
        'Unexpected summary response from the server.',
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        return null;
      }
      throw Exception(
        error.message ?? 'Unable to load this summary. Please try again.',
      );
    }
  }

  @override
  Future<void> saveSummary(SummaryModel summary) async {
    if (await getSummaryForDocument(summary.id) == null) {
      throw StateError('This summary has not been saved by the server.');
    }
  }

  @override
  Future<bool> toggleSaveSummary(String summaryId) async {
    try {
      final response = await _dioClient.dio.post(
        '${ApiEndpoints.summaries}/$summaryId/toggle-save',
      );
      if (response.statusCode == 200 && response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        final bool newSaved = data['is_saved'] == true;
        return newSaved;
      }
      throw Exception('Unexpected server response while updating saved state.');
    } on DioException catch (e) {
      String? serverError;
      final resData = e.response?.data;
      if (resData is Map && resData.containsKey('detail')) {
        serverError = resData['detail']?.toString();
      } else if (e.message != null && e.message!.isNotEmpty) {
        serverError = e.message;
      }
      throw Exception(
        serverError ??
            'Could not update saved state. Please check your connection.',
      );
    }
  }

  @override
  Future<void> deleteSummary(String summaryId) async {
    await _dioClient.dio.delete('${ApiEndpoints.summaries}/$summaryId');
  }
}
