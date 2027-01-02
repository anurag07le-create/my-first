import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/advances_repo.dart';
import '../data/auth_repo.dart';
import '../data/expenses_repo.dart';
import '../data/lots_repo.dart';
import '../data/dupatta_repo.dart';
import '../data/outside_work_repo.dart';
import '../data/patterns_repo.dart';
import '../data/payments_repo.dart';
import '../data/shop_repo.dart';
import '../data/storage_repo.dart';
import '../data/workers_repo.dart';
import '../models/activity.dart';
import '../models/advance.dart';
import '../models/expense.dart';
import '../models/lot.dart';
import '../models/dupatta.dart';
import '../models/outside_work.dart';
import '../models/pattern.dart';
import '../models/payment.dart';
import '../models/profile.dart';
import '../models/shop.dart';
import '../models/worker.dart';

// repositories
final authRepo = Provider((_) => AuthRepo());
final workersRepo = Provider((_) => WorkersRepo());
final lotsRepo = Provider((_) => LotsRepo());
final patternsRepo = Provider((_) => PatternsRepo());
final paymentsRepo = Provider((_) => PaymentsRepo());
final storageRepo = Provider((_) => StorageRepo());
final advancesRepo = Provider((_) => AdvancesRepo());
final shopRepo = Provider((_) => ShopRepo());
final expensesRepo = Provider((_) => ExpensesRepo());
final outsideWorkRepo = Provider((_) => OutsideWorkRepo());
final dupattaRepo = Provider((_) => DupattaRepo());

/// Live dupatta stock (the Dupatta section inventory).
final dupattaStockProvider = StreamProvider<List<DupattaStock>>(
    (ref) => ref.read(dupattaRepo).watchStock());
final dupattaDyingProvider = StreamProvider<List<DupattaDying>>(
    (ref) => ref.read(dupattaRepo).watchDying());
final dupattaAttachProvider = StreamProvider<List<DupattaAttach>>(
    (ref) => ref.read(dupattaRepo).watchAttach());

/// All handwork / outside-job challans (live) — the standalone Handwork module.
final handworkProvider = StreamProvider<List<OutsideWork>>(
    (ref) => ref.read(outsideWorkRepo).watchAll());

/// Outside / handwork job challans for one lot (live).
final lotOutsideWorkProvider = StreamProvider.family<List<OutsideWork>, String>(
    (ref, lotId) => ref.read(outsideWorkRepo).watchForLot(lotId));

// Which side of the app is open for a user who has both: null -> show chooser,
// 'shop' -> Shop (raw material), 'factory' -> the stitching app.
final sideProvider = StateProvider<String?>((_) => null);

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

/// All lines assigned to one worker (for the worker profile).
final workerLinesProvider = StreamProvider.family<List<LotLine>, String>(
    (ref, workerId) => ref.read(lotsRepo).linesForWorker(workerId));

/// The logged-in worker's own payable worker id (find-or-create by login).
final myWorkerIdProvider = FutureProvider<String?>((ref) => ref.read(lotsRepo).ensureMyWorker());

/// The logged-in worker's own rate overrides (for showing their own pay).
final myWorkerRatesProvider =
    FutureProvider<Map<String, num>>((ref) => ref.read(lotsRepo).myWorkerRates());

/// Amount the logged-in worker has already been paid, per lot id.
final myPaidByLotProvider =
    FutureProvider<Map<String, num>>((ref) => ref.read(lotsRepo).myPaidByLot());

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

// --------------------------- shop (raw material) ---------------------------
final fabricTypesProvider =
    StreamProvider<List<FabricType>>((ref) => ref.read(shopRepo).fabricTypes());
final cutPatternsProvider =
    StreamProvider<List<CutPattern>>((ref) => ref.read(shopRepo).cutPatterns());
final jobbersProvider =
    StreamProvider<List<RawJobber>>((ref) => ref.read(shopRepo).jobbers());

/// Raw lots with inward + fabric. Invalidate after inward/challan changes.
final shopLotsProvider = FutureProvider<List<RawLot>>((ref) => ref.read(shopRepo).lots());
final shopLinesProvider =
    FutureProvider<List<RawChallanLine>>((ref) => ref.read(shopRepo).allLines());
final shopChallansProvider =
    FutureProvider<List<RawChallan>>((ref) => ref.read(shopRepo).challans());
/// Soft-deleted rows still inside the 7-day restore window.
final shopDeletedInwardsProvider =
    FutureProvider((ref) => ref.read(shopRepo).deletedInwards());
final shopDeletedChallansProvider =
    FutureProvider<List<RawChallan>>((ref) => ref.read(shopRepo).deletedChallans());
final shopSettingsProvider =
    FutureProvider<ShopSettings>((ref) => ref.read(shopRepo).settings());

/// Remaining metres per raw lot id = received − used across challan lines.
final shopBalancesProvider = Provider<Map<String, num>>((ref) {
  final lots = ref.watch(shopLotsProvider).valueOrNull ?? const [];
  final lines = ref.watch(shopLinesProvider).valueOrNull ?? const [];
  final used = <String, num>{};
  for (final l in lines) {
    if (l.rawLotId != null) used[l.rawLotId!] = (used[l.rawLotId!] ?? 0) + l.metresUsed;
  }
  return {for (final lot in lots) lot.id: lot.metres - (used[lot.id] ?? 0)};
});

/// Refresh all shop data after a write.
void refreshShop(WidgetRef ref) {
  ref.invalidate(shopLotsProvider);
  ref.invalidate(shopLinesProvider);
  ref.invalidate(shopChallansProvider);
  ref.invalidate(shopDeletedInwardsProvider);
  ref.invalidate(shopDeletedChallansProvider);
}

// --------------------------- expenses (admin) ------------------------------
final expensesProvider = StreamProvider<List<Expense>>((ref) => ref.read(expensesRepo).watch());
