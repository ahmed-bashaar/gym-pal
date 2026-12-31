import '../data/models.dart';

// The most one logged set may hold, in the workout and in History.

const maxWeightKg = 999.0;
const maxReps = 999;
const maxDistanceKm = 999.0;

const _maxHoldSeconds = 3600;
const _maxCardioSeconds = 24 * 3600;

int maxSeconds(SetType type) => type == SetType.hold ? _maxHoldSeconds : _maxCardioSeconds;
