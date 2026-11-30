/// Notification texts, kept in one place so they are easy to adjust and test.
///
/// The app only reminds; it never advises on missed or extra doses.
library;

String reminderTitle(String medicineName) => 'Medicine time: $medicineName';

/// e.g. "It's time to take Metformin – 1 tablet, after food."
String reminderBody({
  required String medicineName,
  required String dosage,
  required String foodInstructions,
}) {
  final buffer = StringBuffer("It's time to take $medicineName");
  final dose = dosage.trim();
  if (dose.isNotEmpty) buffer.write(' – $dose');
  final food = foodInstructions.trim();
  if (food.isNotEmpty) {
    buffer.write(', ${food[0].toLowerCase()}${food.substring(1)}');
  }
  buffer.write('.');
  return buffer.toString();
}
