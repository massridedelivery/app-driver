import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:massdrive/core/data/sources/api_error.dart';
import '../../data/sources/job_live_api_service.dart';
import '../../domain/models/active_item.dart';
import '../../domain/repositories/job_live_repository.dart';

@LazySingleton(as: JobLiveRepository)
class JobLiveRepositoryImpl implements JobLiveRepository {
  final JobLiveApiService _apiService;

  JobLiveRepositoryImpl(this._apiService);

  @override
  Future<void> cancelJob(String jobId, Map<String, dynamic> data) async {
    await _apiService.cancelJob(jobId, data);
  }

  @override
  Future<void> arriveAtStop(String jobId, String stopId) async {
    await _apiService.arriveAtStop(jobId, stopId);
  }

  @override
  Future<void> departFromStop(String jobId, String stopId) async {
    await _apiService.departFromStop(jobId, stopId);
  }

  @override
  Future<void> acceptJob(String jobId) async {
    await _apiService.acceptJob(jobId);
  }

  @override
  Future<void> updateJobStatus(String jobId, Map<String, dynamic> data) async {
    await _apiService.updateJobStatus(jobId, data);
  }

  @override
  Future<List<ActiveItem>> getActiveSummary() async {
    final Object? data;
    try {
      data = (await _apiService.getActiveSummary()).data;
    } catch (e) {
      // Idle (404) or endpoint not deployed yet → nothing active.
      if (ApiError.httpOf(e).status == 404) return [];
      rethrow;
    }
    final list = data is Map && data.containsKey('active')
        ? data['active'] ?? const []
        : data;
    // Not the backend's answer (a public Wi-Fi's login page, say).
    if (list is! List) throw const FormatException('active jobs: not a list');
    return list
        .whereType<Map<String, dynamic>>()
        .map(ActiveItem.fromJson)
        .toList();
  }

  @override
  Future<String?> getJobStatus(String jobId) async {
    final Object? data;
    try {
      data = (await _apiService.getJob(jobId)).data;
    } catch (e) {
      // Gone, or no longer this driver's.
      if (ApiError.httpOf(e).status == 404) return null;
      rethrow;
    }
    final job = data is Map && data['job'] is Map ? data['job'] : data;
    final status = job is Map ? job['status'] : null;
    if (status == null) throw const FormatException('job: no status');
    return status.toString().toUpperCase();
  }

  @override
  Future<dynamic> getActiveJob({double? lat, double? lng}) async {
    try {
      final response = await _apiService.getActiveJob(lat: lat, lng: lng);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null; // Gracefully handle "no active job"
      }
      rethrow;
    } catch (e) {
      rethrow;
    }
    return null;
  }

  @override
  Future<dynamic> getActiveOffer({double? lat, double? lng}) async {
    try {
      final response = await _apiService.getActiveOffer(lat: lat, lng: lng);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null;
      }
      rethrow;
    } catch (e) {
      rethrow;
    }
    return null;
  }

  @override
  Future<dynamic> getActiveFoodOrder({double? lat, double? lng}) async {
    try {
      final response = await _apiService.getActiveFoodOrder(lat: lat, lng: lng);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null; // Gracefully handle "no active food order"
      }
      rethrow;
    } catch (e) {
      rethrow;
    }
    return null;
  }
}
