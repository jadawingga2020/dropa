/// Brewing lifecycle states defined by the DROPA product scope.
///
/// Phase 1 only wires [BrewStatus.ready], [BrewStatus.brewing],
/// [BrewStatus.paused] and [BrewStatus.completed] inside the clearly-labelled
/// Demo Mode. Real Scale Mode stays [BrewStatus.idle] until the BLE and
/// brewing-engine phases are implemented and verified on hardware.
enum BrewStatus { idle, ready, brewing, paused, completed }
