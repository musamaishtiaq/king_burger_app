import '../api_client.dart';
import '../../models/display/display_board_dto.dart';

class DisplayApi {
  DisplayApi(this._client);

  final ApiClient _client;

  Future<DisplayBoardDto> getDisplayBoard({
    required String shopId,
    required String lcdDeviceId,
  }) async {
    return _client.requestData(
      () => _client.getJson(
        'shops/$shopId/display-board',
        query: {'lcdDeviceId': lcdDeviceId},
      ),
      DisplayBoardDto.fromJson,
    );
  }

  /// Some API builds resolve the linked LCD slot from the display device JWT.
  Future<DisplayBoardDto> getDisplayBoardForPairedDevice({
    required String shopId,
  }) async {
    return _client.requestData(
      () => _client.getJson('shops/$shopId/display-board'),
      DisplayBoardDto.fromJson,
    );
  }

  Future<DisplayBoardDto> getDisplayBoardByReferenceKey({
    required String shopId,
    required String referenceKey,
  }) async {
    return _client.requestData(
      () => _client.getJson(
        'shops/$shopId/display-board',
        query: {'referenceKey': referenceKey.trim().toUpperCase()},
      ),
      DisplayBoardDto.fromJson,
    );
  }
}
