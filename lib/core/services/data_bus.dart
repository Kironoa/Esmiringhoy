import 'package:flutter/foundation.dart';

class DataBus extends ChangeNotifier {
  int _version = 0;

  int get version => _version;

  void bump() {
    _version++;
    notifyListeners();
  }
}
