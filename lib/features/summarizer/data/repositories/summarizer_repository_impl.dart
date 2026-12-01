import 'dart:convert';
import 'dart:developer' as developer;
import 'package:dio/dio.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../../domain/repositories/summarizer_repository.dart';
import 'mock_summarizer_repository.dart';

class SummarizerRepositoryImpl implements SummarizerRepository {
  final DioClient _dioClient;
  final MockSummarizerRepository _mockFallback;

  SummarizerRepositoryImpl(
    this._dioClient, {
    MockSummarizerRepository? mockFallback,
  }) : _mockFallback = mockFallback ?? MockSummarizerRepository();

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
        final name = fileName ?? (documentTitle.isNotEmpty ? documentTitle : 'document.pdf');
        formData.files.add(
          MapEntry(
            'file',
            MultipartFile.fromBytes(fileBytes, filename: name),
          ),
        );
      } else if (webUrl != null && webUrl.trim().isNotEmpty) {
        formData.fields.add(MapEntry('url', webUrl.trim()));
      } else if (rawText != null && rawText.trim().isNotEmpty) {
        final trimmed = rawText.trim();
        final isHttpUrl = (trimmed.startsWith('http://') || trimmed.startsWith('https://')) &&
            !trimmed.contains('\n') &&
            !trimmed.contains(' ');
        if (isHttpUrl) {
          formData.fields.add(MapEntry('url', trimmed));
        } else {
          formData.fields.add(MapEntry('raw_text', trimmed));
        }
      } else {
        // Fallback to title as context if no payload is provided
        formData.fields.add(MapEntry('raw_text', documentTitle));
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
        final parsed = SummaryModel.fromJson(response.data as Map<String, dynamic>);
        SummaryType resolvedType = type;
        if (type == SummaryType.simpleExplanation && !parsed.focusAreas.contains('simple_explanation')) {
          resolvedType = parsed.summaryLength == SummaryLength.short
              ? SummaryType.shortSummary
              : parsed.summaryLength == SummaryLength.long
                  ? SummaryType.detailedSummary
                  : SummaryType.studyNotes;
        }
        final summary = parsed.copyWith(
          summaryType: resolvedType,
          difficulty: difficulty,
          scope: scope,
        );
        // Cache in mock fallback so immediate offline lookups hit local memory
        await _mockFallback.saveSummary(summary);
        return summary;
      }
      throw Exception('Server returned unexpected status code: ${response.statusCode}');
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
        if (resData is Map && resData.containsKey('detail')) {
          serverError = resData['detail']?.toString();
        } else if (resData is String && resData.isNotEmpty) {
          serverError = resData;
        } else if (e.message != null && e.message!.isNotEmpty) {
          serverError = e.message;
        }
        throw Exception(serverError ?? 'AI summarization failed. Please check your document or connection.');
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
            .map((item) => SummaryModel.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();
        if (list.isNotEmpty) {
          return list;
        }
      }
    } catch (e) {
      developer.log(
        'Could not fetch remote summaries, falling back to local cache: $e',
        name: 'SummarizerRepositoryImpl',
      );
    }

    return _mockFallback.getRecentSummaries();
  }

  @override
  Future<SummaryModel?> getSummaryForDocument(String documentId) async {
    try {
      final response = await _dioClient.dio.get('${ApiEndpoints.summaries}/$documentId');
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        return SummaryModel.fromJson(response.data as Map<String, dynamic>);
      }
    } catch (_) {}

    return _mockFallback.getSummaryForDocument(documentId);
  }

  @override
  Future<void> saveSummary(SummaryModel summary) async {
    await _mockFallback.saveSummary(summary);
  }

  @override
  Future<bool> toggleSaveSummary(String summaryId) async {
    if (summaryId.startsWith('sum-demo-')) {
      return _mockFallback.toggleSaveSummary(summaryId);
    }

    try {
      final response = await _dioClient.dio.post(
        '${ApiEndpoints.summaries}/$summaryId/toggle-save',
      );
      if (response.statusCode == 200 && response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        final bool newSaved = data['is_saved'] == true;
        // Keep local cache aligned with server state
        final cached = await _mockFallback.getSummaryForDocument(summaryId);
        if (cached != null) {
          await _mockFallback.saveSummary(cached.copyWith(isSaved: newSaved));
        } else {
          final recents = await _mockFallback.getRecentSummaries();
          for (final item in recents) {
            if (item.id == summaryId) {
              await _mockFallback.saveSummary(item.copyWith(isSaved: newSaved));
              break;
            }
          }
        }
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
        serverError ?? 'Could not update saved state. Please check your connection.',
      );
    }
  }

  @override
  Future<void> deleteSummary(String summaryId) async {
    try {
      await _dioClient.dio.delete('${ApiEndpoints.summaries}/$summaryId');
    } catch (_) {}

    await _mockFallback.deleteSummary(summaryId);
  }
}
