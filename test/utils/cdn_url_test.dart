import 'package:PiliPlus/models/common/video/cdn_type.dart';
import 'package:PiliPlus/plugin/pl_player/models/data_source.dart';
import 'package:PiliPlus/utils/video_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cosov =
      'https://upos-sz-mirrorcosov.bilivideo.com/upgcxcode/01/video.m4s'
      '?os=cosovbv&upsig=cosov-signature';
  const akamai =
      'https://upos-hz-mirrorakam.akamaized.net/upgcxcode/01/video.m4s'
      '?os=akam&upsig=akamai-signature&hdnts=exp%3D123~hmac%3Dabc&x=one%2btwo';
  const mcdn = 'https://example.mcdn.bilivideo.cn:4483/v1/resource/video.m4s';

  setUp(() {
    VideoUtils.cdnService = CDNService.akamai;
    VideoUtils.disableAudioCDN = false;
  });

  test('automatic recovery keeps an alternate signed URL byte-for-byte', () {
    VideoUtils.cdnService = CDNService.backupUrl;
    expect(VideoUtils.backupFor(cosov, [cosov, mcdn, akamai]), akamai);
    expect(VideoUtils.backupFor(akamai, [cosov, akamai]), cosov);
  });

  test('does not override a pinned CDN, custom URL or use an unsafe mirror', () {
    expect(VideoUtils.backupFor(akamai, [cosov, akamai]), isNull);
    VideoUtils.cdnService = CDNService.backupUrl;
    expect(VideoUtils.backupFor('custom', [cosov, akamai]), isNull);
    expect(
      VideoUtils.backupFor(cosov, [
        cosov,
        mcdn,
        akamai.replaceFirst('https:', 'http:'),
        akamai.replaceFirst('.net/', '.net.example.com/'),
        cosov.replaceFirst('01/', '02/'),
      ]),
      isNull,
    );
  });

  test('one fallback keeps bitrate and the other track, without a loop', () {
    final source = NetworkSource(
      videoSource: cosov,
      audioSource: 'audio',
      videoBitsPerSecond: 16000000,
      backupVideo: akamai,
    );
    expect(source.alternate(audioOnly: true), isNull);
    final next = source.alternate(audioOnly: false)!;
    expect(next.videoSource, akamai);
    expect(next.videoBitsPerSecond, source.videoBitsPerSecond);
    expect(next.audioSource, 'audio');
    expect(next.alternate(audioOnly: false), isNull);
  });

  test('a range probe only replaces the track it checked', () {
    final source = NetworkSource(
      videoSource: cosov,
      audioSource: 'audio',
      backupVideo: akamai,
      backupAudio: 'alternate-audio',
    );
    final video = source.alternate(audioOnly: false, checkedOnly: true)!;
    expect(video.videoSource, akamai);
    expect(video.audioSource, 'audio');
    final audio = source.alternate(audioOnly: true, checkedOnly: true)!;
    expect(audio.videoSource, cosov);
    expect(audio.audioSource, 'alternate-audio');
    expect(source.alternate(audioOnly: false)!.audioSource, 'alternate-audio');
  });

  test('Akamai selects its signed backup without changing any bytes', () {
    expect(VideoUtils.getCdnUrl([cosov, akamai]), akamai);
  });

  test('Akamai keeps a signed primary URL', () {
    expect(VideoUtils.getCdnUrl([akamai, cosov]), akamai);
  });

  test('Akamai finds its backup after a relay URL', () {
    expect(VideoUtils.getCdnUrl([mcdn, cosov, akamai]), akamai);
  });

  test('missing Akamai backup preserves the original primary URL', () {
    expect(VideoUtils.getCdnUrl([cosov]), cosov);
    expect(VideoUtils.getCdnUrl([mcdn, cosov]), mcdn);
  });

  test('Akamai selects the signed audio backup too', () {
    expect(VideoUtils.getCdnUrl([cosov, akamai], isAudio: true), akamai);
  });

  test('disabled audio CDN still keeps the original audio mirror', () {
    VideoUtils.disableAudioCDN = true;
    expect(VideoUtils.getCdnUrl([cosov, akamai], isAudio: true), cosov);
    expect(VideoUtils.getCdnUrl([cosov, akamai]), akamai);
  });

  test('base and backup selection retain their existing behavior', () {
    expect(
      VideoUtils.getCdnUrl([
        mcdn,
        cosov,
        akamai,
      ], defaultCDNService: CDNService.baseUrl),
      mcdn,
    );
    expect(
      VideoUtils.getCdnUrl([
        mcdn,
        cosov,
        akamai,
      ], defaultCDNService: CDNService.backupUrl),
      cosov,
    );
  });

  test('other configured mirrors retain their existing behavior', () {
    expect(
      VideoUtils.getCdnUrl([cosov, akamai], defaultCDNService: CDNService.ali),
      Uri.parse(cosov).replace(host: CDNService.ali.host).toString(),
    );
  });

  test('Akamai hostname must match exactly', () {
    const lookalike =
        'https://upos-hz-mirrorakam.akamaized.net.example.com/video.m4s';
    expect(VideoUtils.getCdnUrl([cosov, lookalike, akamai]), akamai);
    expect(VideoUtils.getCdnUrl([cosov, lookalike]), cosov);
  });
}
