/// The muscles of a library exercise, main ones first; empty for custom exercises.
List<String> musclesOf(String exerciseId) => muscleMap[exerciseId] ?? const [];

/// Muscles each library exercise works, main ones first. Custom exercises have none.
const muscleMap = <String, List<String>>{
  'back-squat': [_frontOfThighs, _glutes, _lowerBack],
  'deadlift': [_backOfThighs, _glutes, _lowerBack, _upperBack],
  'romanian-deadlift': [_backOfThighs, _glutes, _lowerBack],
  'leg-press': [_frontOfThighs, _glutes],
  'goblet-squat': [_frontOfThighs, _glutes, _belly],
  'db-lunge': [_frontOfThighs, _glutes],
  'leg-curl': [_backOfThighs],
  'bw-squat': [_frontOfThighs, _glutes],
  'glute-bridge': [_glutes, _backOfThighs],
  'bench-press': [_chest, _frontOfShoulders, _backOfArms],
  'overhead-press': [_frontOfShoulders, _backOfArms, _upperBack],
  'incline-db-press': [_chest, _frontOfShoulders, _backOfArms],
  'db-shoulder-press': [_frontOfShoulders, _backOfArms],
  'lateral-raise': [_sideOfShoulders],
  'triceps-pushdown': [_backOfArms],
  'cable-fly': [_chest, _frontOfShoulders],
  'push-up': [_chest, _frontOfShoulders, _backOfArms],
  'barbell-row': [_upperBack, _sidesOfBack, _frontOfArms],
  'lat-pulldown': [_sidesOfBack, _frontOfArms],
  'seated-row': [_upperBack, _sidesOfBack, _frontOfArms],
  'db-row': [_sidesOfBack, _upperBack, _frontOfArms],
  'face-pull': [_backOfShoulders, _upperBack],
  'db-curl': [_frontOfArms],
  'pull-up': [_sidesOfBack, _frontOfArms, _upperBack],
  'plank': [_belly, _lowerBack],
  'side-plank': [_sidesOfBelly, _belly],
  'hollow-hold': [_belly],
  'dead-bug': [_belly],
  'bird-dog': [_lowerBack, _belly, _glutes],
  'crunch': [_belly],
  'treadmill': [_heartAndLungs, _frontOfThighs, _calves],
  'rower': [_heartAndLungs, _upperBack, _frontOfThighs],
  'front-squat': [_frontOfThighs, _glutes, _upperBack],
  'hip-thrust': [_glutes, _backOfThighs],
  'leg-extension': [_frontOfThighs],
  'calf-raise': [_calves],
  'bulgarian-split-squat': [_frontOfThighs, _glutes],
  'step-up': [_frontOfThighs, _glutes],
  'db-rdl': [_backOfThighs, _glutes, _lowerBack],
  'reverse-lunge': [_frontOfThighs, _glutes],
  'wall-sit': [_frontOfThighs],
  'bw-calf-raise': [_calves],
  'incline-bench': [_chest, _frontOfShoulders, _backOfArms],
  'close-grip-bench': [_backOfArms, _chest],
  'db-bench-press': [_chest, _frontOfShoulders, _backOfArms],
  'machine-chest-press': [_chest, _frontOfShoulders, _backOfArms],
  'cable-lateral-raise': [_sideOfShoulders],
  'overhead-triceps-ext': [_backOfArms],
  'db-skull-crusher': [_backOfArms],
  'db-fly': [_chest, _frontOfShoulders],
  'chin-up': [_sidesOfBack, _frontOfArms],
  'inverted-row': [_upperBack, _sidesOfBack, _frontOfArms],
  'incline-db-row': [_upperBack, _sidesOfBack, _frontOfArms],
  'machine-row': [_upperBack, _sidesOfBack, _frontOfArms],
  'barbell-curl': [_frontOfArms],
  'hammer-curl': [_frontOfArms, _forearms],
  'rear-delt-fly': [_backOfShoulders, _upperBack],
  'db-shrug': [_upperBack],
  'mountain-climber': [_belly, _heartAndLungs, _frontOfShoulders],
  'russian-twist': [_sidesOfBelly, _belly],
  'leg-raise': [_belly],
  'hanging-knee-raise': [_belly, _forearms],
  'ab-wheel': [_belly, _sidesOfBack],
  'cable-crunch': [_belly],
  'pallof-press': [_sidesOfBelly, _belly],
  'exercise-bike': [_heartAndLungs, _frontOfThighs],
  'elliptical': [_heartAndLungs, _frontOfThighs, _glutes],
  'stair-climber': [_heartAndLungs, _glutes, _frontOfThighs],
  'outdoor-run': [_heartAndLungs, _frontOfThighs, _calves],
  'jump-rope': [_heartAndLungs, _calves],
  'pike-push-up': [_frontOfShoulders, _backOfArms],
  'bench-dip': [_backOfArms, _chest],
  'pec-deck': [_chest, _frontOfShoulders],
  'hack-squat': [_frontOfThighs, _glutes],
  'smith-squat': [_frontOfThighs, _glutes],
  'seated-calf-raise': [_calves],
  'hip-abduction': [_glutes],
  // shortcut: muscles.json has no inner-thigh layer, so adductors show as front of thighs; add one with the art.
  'hip-adduction': [_frontOfThighs],
  'preacher-curl': [_frontOfArms],
  'cable-curl': [_frontOfArms],
  'ez-bar-curl': [_frontOfArms, _forearms],
  'dip': [_backOfArms, _chest, _frontOfShoulders],
  'upright-row': [_sideOfShoulders, _upperBack],
  'arnold-press': [_frontOfShoulders, _sideOfShoulders, _backOfArms],
  't-bar-row': [_upperBack, _sidesOfBack, _frontOfArms],
  'db-pullover': [_sidesOfBack, _chest],
  'good-morning': [_backOfThighs, _glutes, _lowerBack],
  'sumo-deadlift': [_glutes, _backOfThighs, _frontOfThighs, _lowerBack],
  'barbell-lunge': [_frontOfThighs, _glutes],
  'kb-swing': [_glutes, _backOfThighs, _lowerBack, _heartAndLungs],
  'kb-goblet-squat': [_frontOfThighs, _glutes, _belly],
  'burpee': [_heartAndLungs, _chest, _frontOfThighs],
  'box-jump': [_frontOfThighs, _glutes, _calves],
  'farmers-carry': [_forearms, _upperBack, _sidesOfBelly],
};

// Plain-language names. The muscle drawing looks its layers up by them.
const _frontOfThighs = 'Front of thighs';
const _backOfThighs = 'Back of thighs';
const _glutes = 'Glutes';
const _calves = 'Calves';
const _chest = 'Chest';
const _frontOfShoulders = 'Front of shoulders';
const _sideOfShoulders = 'Side of shoulders';
const _backOfShoulders = 'Back of shoulders';
const _backOfArms = 'Back of arms';
const _frontOfArms = 'Front of arms';
const _upperBack = 'Upper back';
const _sidesOfBack = 'Sides of back';
const _lowerBack = 'Lower back';
const _belly = 'Belly';
const _sidesOfBelly = 'Sides of belly';
const _forearms = 'Forearms';
const _heartAndLungs = 'Heart and lungs';
