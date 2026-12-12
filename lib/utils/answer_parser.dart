import '../models/task_item.dart';

class ParsedAnswer {
  String status;
  String note;

  ParsedAnswer({required this.status, this.note = ''});
}

// Lowercases, removes punctuation, keeps English letters, digits and Devanagari,
// and pads with spaces so whole words can be matched
String _normalize(String text) {
  String lower = text.toLowerCase();
  String cleaned = lower.replaceAll(RegExp(r'[^a-z0-9\u0900-\u097F\s]'), ' ');
  String squeezed = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  return ' $squeezed ';
}

bool _hasAny(String padded, List<String> words) {
  for (int i = 0; i < words.length; i++) {
    if (padded.contains(' ${words[i]} ')) {
      return true;
    }
  }
  return false;
}

// Understands English, Hindi and Hinglish answers such as
// "done", "partly, 3 of 5", "nahi hua", "ho gaya", "थोड़ा किया".
// Returns null when it cannot tell.
ParsedAnswer? parseAnswer(String spoken) {
  String padded = _normalize(spoken);

  List<String> notDoneStrong = [
    'not done', 'not finished', 'not completed', 'did not', 'didn t',
    'could not', 'couldn t', 'not yet', 'not at all',
    'nahi hua', 'nahi kiya', 'nahin hua', 'nahi ho paya', 'nahi hui',
    'नहीं हुआ', 'नहीं किया', 'नहीं हो पाया',
  ];

  List<String> partialWords = [
    'partly', 'partially', 'partial', 'half', 'some', 'little', 'almost',
    'incomplete', 'aadha', 'adha', 'aadhi', 'adhura', 'thoda', 'thodi', 'kuch',
    'आधा', 'आधी', 'अधूरा', 'थोड़ा', 'थोड़ी', 'कुछ',
  ];

  List<String> doneWords = [
    'done', 'finished', 'completed', 'complete', 'yes', 'yeah', 'yep', 'yup',
    'did', 'ok', 'okay', 'haan', 'han', 'ho gaya', 'hogaya', 'ho gya',
    'ho gayi', 'kar liya', 'kar li', 'kiya',
    'पूरा', 'हो गया', 'हो गई', 'कर लिया', 'हाँ', 'हां',
  ];

  List<String> notDoneWords = [
    'no', 'nope', 'nahi', 'nahin', 'nai', 'skipped', 'skip', 'missed',
    'forgot', 'cancelled', 'cancel', 'नहीं', 'नही',
  ];

  if (_hasAny(padded, notDoneStrong)) {
    return ParsedAnswer(status: TaskStatus.notDone);
  }
  if (_hasAny(padded, partialWords)) {
    return ParsedAnswer(status: TaskStatus.partial, note: spoken.trim());
  }
  if (_hasAny(padded, doneWords)) {
    return ParsedAnswer(status: TaskStatus.done);
  }
  if (_hasAny(padded, notDoneWords)) {
    return ParsedAnswer(status: TaskStatus.notDone);
  }
  return null;
}
