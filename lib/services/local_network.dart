/// Local names and RFC1918 IPv4 addresses used for local development only.
bool isLocalNetworkHost(String host) {
  final value = host.toLowerCase();
  if (value == 'localhost' || value.endsWith('.local')) return true;
  final parts = value.split('.');
  if (parts.length != 4) return false;
  final octets = parts.map(int.tryParse).toList();
  if (octets.any((part) => part == null || part < 0 || part > 255))
    return false;
  return octets[0] == 10 ||
      octets[0] == 127 ||
      (octets[0] == 192 && octets[1] == 168) ||
      (octets[0] == 172 && octets[1]! >= 16 && octets[1]! <= 31);
}
