import 'dart:math';

String generateRoomCode([Random? rng]) {
  final r = rng ?? Random();
  final n = r.nextInt(10000);
  return n.toString().padLeft(4, '0');
}
