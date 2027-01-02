import 'package:intl/intl.dart';

String proposal(DateTime time) =>
    'Proposed time · ${time.toUtc().toIso8601String()}';
DateTime? proposedTime(String? text) {
  final first = (text ?? '').split('\n').first;
  const prefix = 'Proposed time · ';
  if (!first.startsWith(prefix) || !first.endsWith('Z')) return null;
  final date = DateTime.tryParse(first.substring(prefix.length));
  return date?.toLocal();
}

Uri reminder(DateTime start, int minutes) {
  String stamp(DateTime d) =>
      DateFormat("yyyyMMdd'T'HHmmss'Z'", 'en_US').format(d.toUtc());
  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': 'XChangeHub skill exchange',
    'dates': '${stamp(start)}/${stamp(start.add(Duration(minutes: minutes)))}',
    'details': 'Open My Exchanges in XChangeHub to join the peer call.',
  });
}

bool overlaps(DateTime a, int minutes, DateTime b, int otherMinutes) =>
    a.isBefore(b.add(Duration(minutes: otherMinutes))) &&
    b.isBefore(a.add(Duration(minutes: minutes)));

String displayProposal(String message) {
  final time = proposedTime(message);
  if (time == null) return message;
  return [
    'Suggested · ${DateFormat.yMMMd().add_jm().format(time)}',
    ...message.split('\n').skip(1),
  ].join('\n');
}
