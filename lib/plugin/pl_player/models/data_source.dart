import 'package:PiliPlus/utils/path_utils.dart';
import 'package:path/path.dart' as path;

sealed class DataSource {
  final String videoSource;
  final String? audioSource;

  DataSource({
    required this.videoSource,
    required this.audioSource,
  });
}

class NetworkSource extends DataSource {
  final int? videoBitsPerSecond;
  final String? backupVideo;
  final String? backupAudio;

  NetworkSource({
    this.backupVideo,
    this.backupAudio,
    this.videoBitsPerSecond,
    required super.videoSource,
    required super.audioSource,
  });

  NetworkSource? alternate({
    required bool audioOnly,
    bool checkedOnly = false,
  }) {
    // A successful VOD range probe says nothing about the other track.
    final video = audioOnly ? null : backupVideo;
    final audio = checkedOnly && !audioOnly ? null : backupAudio;
    if (video == null && audio == null) return null;
    return NetworkSource(
      videoSource: video ?? videoSource,
      audioSource: audio ?? audioSource,
      videoBitsPerSecond: videoBitsPerSecond,
    );
  }
}

class FileSource extends DataSource {
  final String dir;
  final bool isMp4;

  FileSource({
    required this.dir,
    required this.isMp4,
    required bool hasDashAudio,
    required String typeTag,
  }) : super(
         videoSource: path.join(
           dir,
           typeTag,
           isMp4 ? PathUtils.videoNameType1 : PathUtils.videoNameType2,
         ),
         audioSource: isMp4 || !hasDashAudio
             ? null
             : path.join(dir, typeTag, PathUtils.audioNameType2),
       );
}
