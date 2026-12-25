import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Runs heavy pixel work on another isolate. Tests replace it.
class Worker {
  const Worker();

  Future<R> run<Q, R>(ComputeCallback<Q, R> job, Q message) =>
      compute(job, message);
}

final workerProvider = Provider<Worker>((ref) => const Worker());
