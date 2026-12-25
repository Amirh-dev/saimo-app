/// Saimo's own vibration for the end of a task: a soft heartbeat, twice, then
/// one breath that swells and fades. It says «this is Saimo» to a student who
/// keeps the phone's sound low, without the hard buzz of a call or a message.
library;

/// For phones that can set the strength: how long each step lasts (ms) and
/// how strong it is (0 is off, 255 the strongest the phone can do).
const List<({int ms, int strength})> timerEndHeartbeat = [
  (ms: 0, strength: 0),
  // da-dum
  (ms: 60, strength: 110),
  (ms: 110, strength: 0),
  (ms: 90, strength: 150),
  (ms: 380, strength: 0),
  // da-dum
  (ms: 60, strength: 110),
  (ms: 110, strength: 0),
  (ms: 90, strength: 150),
  (ms: 380, strength: 0),
  // the breath
  (ms: 70, strength: 45),
  (ms: 70, strength: 90),
  (ms: 120, strength: 140),
  (ms: 90, strength: 95),
  (ms: 90, strength: 55),
  (ms: 90, strength: 25),
];

/// The same rhythm as plain off/on times, for phones without strength control
/// and for the notification, whose channel takes no strengths. The pulses are
/// shorter: that is what keeps them light at the phone's one strength.
const List<int> timerEndPulses = [0, 45, 125, 65, 405, 45, 125, 65, 405, 220];
