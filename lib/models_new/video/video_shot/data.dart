import 'package:PiliPlus/utils/extension/iterable_ext.dart';
import 'package:PiliPlus/utils/extension/string_ext.dart';

class VideoShotData {
  String? pvdata;
  int imgXLen;
  int imgYLen;
  double imgXSize;
  double imgYSize;
  late final int totalPerImage = imgXLen * imgYLen;
  List<String> image;
  List<int> index;

  // Upper bound preserves repeated timestamps and the two leading entries
  // in the videoshot index without scanning the entire video on every move.
  int frameAt(int seconds) {
    var lo = 0;
    var hi = index.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (index[mid] <= seconds) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo < 2 ? 0 : lo - 2;
  }

  VideoShotData({
    this.pvdata,
    required this.imgXLen,
    required this.imgYLen,
    required this.imgXSize,
    required this.imgYSize,
    required this.image,
    required this.index,
  });

  factory VideoShotData.fromJson(Map<String, dynamic> json) => VideoShotData(
    pvdata: json["pvdata"],
    imgXLen: json["img_x_len"],
    imgYLen: json["img_y_len"],
    imgXSize: (json["img_x_size"] as num).toDouble(),
    imgYSize: (json["img_y_size"] as num).toDouble(),
    image: (json["image"] as List)
        .map((e) => (e as String).http2https)
        .toList(),
    index: (json["index"] as List).fromCast(),
  );
}
