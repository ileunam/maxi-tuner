/// Descriptions for TalkBack. They are not visible on the screen.
const String noReadingDescription = 'Sin lectura';

String readingDescription({
  required String name,
  required int octave,
  required double cents,
  required bool inTune,
}) {
  final note = name.length > 1
      ? '${name[0]} sostenido $octave'
      : '$name$octave';
  if (inTune) return '$note, afinada';
  return cents < 0 ? '$note, nota baja' : '$note, nota alta';
}
