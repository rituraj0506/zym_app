/// One gym of the member's login.
class MyGym {
  final String memberId;
  final String name;
  final String address;
  final String status; // active, expired, paused, …
  final DateTime? expiry;
  final bool running;
  final bool current;

  const MyGym({
    required this.memberId,
    required this.name,
    this.address = '',
    this.status = 'active',
    this.expiry,
    this.running = false,
    this.current = false,
  });

  factory MyGym.fromJson(Map json) => MyGym(
        memberId: '${json['memberId'] ?? ''}',
        name: '${json['gymName'] ?? ''}',
        address: '${json['address'] ?? ''}',
        status: '${json['status'] ?? ''}',
        expiry: DateTime.tryParse('${json['expiryDate']}')?.toLocal(),
        running: json['running'] == true,
        current: json['current'] == true,
      );
}
