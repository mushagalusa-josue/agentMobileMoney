import 'api_client.dart';
import 'server_money.dart';

typedef TransactionRecipient = ({String id, String name});

Future<List<TransactionRecipient>> loadCreatedClientRecipients(
  ApiClient api,
) async => [
  for (final account in await api.allPages('/users', {'role': 'user'}))
    if (account case {
      'id': final String id,
      'name': final String name,
    } when uuidPattern.hasMatch(id))
      (id: id, name: name),
];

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
        recipients.putIfAbsent(id, () => (id: id, name: name));
      }
    }
  }
  return recipients.values.toList();
}
