import 'package:get/get.dart';

import 'chat_history_search_logic.dart';

class ChatHistorySearchBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => ChatHistorySearchLogic());
  }
}
