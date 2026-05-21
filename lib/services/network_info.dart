import 'package:network_info_plus/network_info_plus.dart';

class NetworkInfoService {
  final NetworkInfo _info = NetworkInfo();

  Future<String?> getLanIp() async {
    try {
      return await _info.getWifiIP();
    } catch (_) {
      return null;
    }
  }
}
