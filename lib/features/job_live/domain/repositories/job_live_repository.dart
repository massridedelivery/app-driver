import 'package:massdrive/features/job_live/domain/models/active_item.dart';

abstract class JobLiveRepository {
  Future<void> cancelJob(String jobId, Map<String, dynamic> data);
  Future<void> arriveAtStop(String jobId, String stopId);
  Future<void> departFromStop(String jobId, String stopId);
  Future<void> updateJobStatus(String jobId, Map<String, dynamic> data);
  Future<void> acceptJob(String jobId);

  /// Cross-vertical active index (SCRUM-45). `[]` only when the backend says
  /// the driver is idle; throws when it couldn't be asked.
  Future<List<ActiveItem>> getActiveSummary();

  /// A ride's status now (GET /api/driver/jobs/:id), upper-case; null when
  /// it's gone or no longer theirs (404). Throws when it couldn't be asked.
  Future<String?> getJobStatus(String jobId);

  Future<dynamic> getActiveJob({double? lat, double? lng});
  Future<dynamic> getActiveOffer({double? lat, double? lng});
  Future<dynamic> getActiveFoodOrder({double? lat, double? lng});
}
