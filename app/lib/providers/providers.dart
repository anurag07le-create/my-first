import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/advances_repo.dart';
import '../data/auth_repo.dart';
import '../data/lots_repo.dart';
import '../data/patterns_repo.dart';
import '../data/payments_repo.dart';
import '../data/storage_repo.dart';
import '../data/workers_repo.dart';
import '../models/activity.dart';
import '../models/advance.dart';
import '../models/lot.dart';
import '../models/pattern.dart';
import '../models/payment.dart';
import '../models/profile.dart';
import '../models/worker.dart';

// repositories
final authRepo = Provider((_) => AuthRepo());
final workersRepo = Provider((_) => WorkersRepo());
final lotsRepo = Provider((_) => LotsRepo());
final patternsRepo = Provider((_) => PatternsRepo());
final paymentsRepo = Provider((_) => PaymentsRepo());
final storageRepo = Provider((_) => StorageRepo());
final advancesRepo = Provider((_) => AdvancesRepo());

// auth + profile
final authStateProvider = StreamProvider((ref) => ref.read(authRepo).authChanges);

final profileProvider = FutureProvider<Profile?>((ref) async {
  // Only reload when the signed-in user actually changes (not on hourly token
  // refresh / userUpdated), so the shell isn't torn down underneath the user.
  final userId = ref.watch(authStateProvider.select((s) => s.valueOrNull?.session?.user.id));
  if (userId == null) return null;
  return ref.read(authRepo).loadProfile();
});

// data streams
final lotsProvider = StreamProvider<List<Lot>>((ref) => ref.read(lotsRepo).watch());
final workersProvider = StreamProvider<List<Worker>>((ref) => ref.read(workersRepo).watch());
final patternsProvider = StreamProvider<List<RatePattern>>((ref) => ref.read(patternsRepo).watch());

final lotLinesProvider =
    StreamProvider.family<List<LotLine>, String>((ref, lotId) => ref.read(lotsRepo).lines(lotId));
final lotGroupsProvider =
    FutureProvider.family<List<LotGroup>, String>((ref, lotId) => ref.read(lotsRepo).groups(lotId));
final lotActivityProvider = StreamProvider.family<List<ActivityEvent>, String>(
    (ref, lotId) => ref.read(lotsRepo).activity(lotId));

/// Lines (across all lots) submitted by a worker and awaiting admin approval.
final pendingLinesProvider = StreamProvider<List<LotLine>>((ref) => ref.read(lotsRepo).pendingLines());

// dues (admin). Invalidate after recording a payment.
final duesProvider = FutureProvider<List<PayItem>>((ref) => ref.read(paymentsRepo).computeDues());

// advances / loans (admin)
final advancesProvider = StreamProvider<List<Advance>>((ref) => ref.read(advancesRepo).watch());

/// worker id -> outstanding advance balance (given - repaid).
final advanceBalanceProvider = Provider<Map<String, num>>((ref) {
  final list = ref.watch(advancesProvider).valueOrNull ?? const [];
  final m = <String, num>{};
  for (final a in list) {
    m[a.workerId] = (m[a.workerId] ?? 0) + a.signed;
  }
  return m;
});

// id -> worker for name lookups
final workerMapProvider = Provider<Map<String, Worker>>((ref) {
  final ws = ref.watch(workersProvider).valueOrNull ?? const [];
  return {for (final w in ws) w.id: w};
});

/// Worker name by id, '' if unknown.
String workerName(Ref ref, String? id) =>
    id == null ? '' : (ref.read(workerMapProvider)[id]?.fullName ?? '');
