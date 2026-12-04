import 'api_client.dart';
import 'server_money.dart';

typedef TransactionRecipient = ({String id, String name, String? phoneNumber});

String? recipientPhone(Json person) {
  final phone = person['phoneNumber'];
  if (phone is! String || phone.isEmpty) return null;
  return [
    person['countryNumberPrefix'],
    phone,
  ].whereType<String>().where((part) => part.isNotEmpty).join(' ');
}

Future<List<TransactionRecipient>> loadTransactionRecipients(
  ApiClient api,
  ApiUser user,
) async {
  final history = await api.allPages(transactionsPath, {});
  final role = user.role == 'agent' ? 'user' : 'agent';
  final recipients = <String, TransactionRecipient>{};
  for (final transaction in history) {
    for (final key in ['sendingPerson', 'receivingPerson']) {
      if (transaction[key] case {
        'role': final String personRole,
        'id': final String id,
        'name': final String name,
      } when personRole == role && uuidPattern.hasMatch(id) && id != user.id) {
        recipients.putIfAbsent(
          id,
          () => (
            id: id,
            name: name,
            phoneNumber: recipientPhone(transaction[key] as Json),
          ),
        );
      }
    }
  }
  return recipients.values.toList();
}
