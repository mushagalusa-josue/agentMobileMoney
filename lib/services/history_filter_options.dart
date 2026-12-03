import 'api_client.dart';
import 'server_money.dart';

typedef HistoryFilterOptions = Map<String, Map<String, String>>;

Future<HistoryFilterOptions> loadHistoryFilterOptions({
  required ApiClient api,
  required ApiUser user,
  required bool adjustments,
  required List<Json> operators,
}) async {
  final options = <String, Map<String, String>>{};
  if (user.role == 'superAdmin') {
    options['operatorId'] = _names(operators);
  }
  if (adjustments) {
    final data = await Future.wait([
      api.allPages('/agents', {}),
      api.allPages(adjustmentsPath, {}),
    ]);
    options['agentId'] = _names(data[0]);
    options['userId'] = _names(data[1].map((entry) => entry['user']));
  } else if (user.manages) {
    final names = _names(await api.allPages('/users', {}));
    options['sendingPersonId'] = names;
    options['receivingPersonId'] = names;
  } else {
    final history = await api.allPages(transactionsPath, {});
    options['sendingPersonId'] = _names(
      history.map((entry) => entry['sendingPerson']),
    );
    options['receivingPersonId'] = _names(
      history.map((entry) => entry['receivingPerson']),
    );
  }
  return options;
}

Map<String, String> _names(Iterable<Object?> people) {
  final names = <String, String>{
    for (final person in people)
      if (person case {'id': final String id, 'name': final String name})
        id: name,
  };
  final sorted = names.entries.toList()
    ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
  return Map.fromEntries(sorted);
}
