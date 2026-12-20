import 'dart:async';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

class TrackItem {
  final String path;
  final String fileName;
  final String title;
  final String artist;
  final Duration duration;

  TrackItem({
    required this.path,
    required this.fileName,
    required this.title,
    this.artist = 'ProStüdyo',
    this.duration = Duration.zero,
  });
}

class ProAudioService extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  final List<TrackItem> songs = [];
  final List<TrackItem> upNextQueue = [];
  final Set<String> favorites = {};

  TrackItem? currentSong;
  bool isPlaying = false;
  bool pureStudioAudio = true;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  double vuLeftDB = -20.0;
  double vuRightDB = -20.0;
  int? sleepMinutesRemaining;

  Timer? _vuTimer;
  Timer? _sleepTimer;
  final Random _rng = Random();

  ProAudioService() {
    _player.onPositionChanged.listen((p) {
      position = p;
      notifyListeners();
    });
    _player.onDurationChanged.listen((d) {
      duration = d;
      notifyListeners();
    });
    _player.onPlayerStateChanged.listen((state) {
      isPlaying = state == PlayerState.playing;
      if (!isPlaying) {
        vuLeftDB = -20.0;
        vuRightDB = -20.0;
      }
      notifyListeners();
    });
    _player.onPlayerComplete.listen((_) => nextTrack());
  }

  void setVUMonitoring(bool active) {
    _vuTimer?.cancel();
    if (!active) {
      vuLeftDB = -20.0;
      vuRightDB = -20.0;
      return;
    }
    _vuTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!isPlaying) {
        vuLeftDB += (-20.0 - vuLeftDB) * 0.25;
        vuRightDB += (-20.0 - vuRightDB) * 0.25;
      } else {
        final t = position.inMilliseconds / 1000.0;
        final beat = (sin(t * 9.6).abs() * 14.0) - 13.0;
        final targetL = (beat + (_rng.nextDouble() * 4.0 - 1.5)).clamp(-20.0, 2.5);
        final targetR = (beat + (_rng.nextDouble() * 4.0 - 1.8)).clamp(-20.0, 2.5);
        vuLeftDB += (targetL - vuLeftDB) * (targetL > vuLeftDB ? 0.45 : 0.22);
        vuRightDB += (targetR - vuRightDB) * (targetR > vuRightDB ? 0.45 : 0.22);
      }
      notifyListeners();
    });
  }

  Future<void> pickAndImportAudio() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: true,
    );
    if (res == null) return;
    for (final f in res.files) {
      final path = f.path;
      if (path == null) continue;
      if (songs.any((s) => s.path == path)) continue;
      final name = f.name;
      final title = name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
      songs.add(TrackItem(path: path, fileName: name, title: title));
    }
    notifyListeners();
  }

  Future<void> playTrack(TrackItem track) async {
    currentSong = track;
    await _player.play(DeviceFileSource(track.path));
    isPlaying = true;
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (isPlaying) {
      await _player.pause();
    } else if (currentSong != null) {
      await _player.resume();
    } else if (songs.isNotEmpty) {
      await playTrack(songs.first);
    }
  }

  Future<void> seek(Duration to) async {
    await _player.seek(to);
  }

  Future<void> nextTrack() async {
    if (upNextQueue.isNotEmpty) {
      final next = upNextQueue.removeAt(0);
      await playTrack(next);
      return;
    }
    if (songs.isEmpty) return;
    final idx = currentSong == null ? 0 : (songs.indexOf(currentSong!) + 1) % songs.length;
    await playTrack(songs[idx]);
  }

  Future<void> previousTrack() async {
    if (songs.isEmpty) return;
    final idx = currentSong == null ? 0 : (songs.indexOf(currentSong!) - 1 + songs.length) % songs.length;
    await playTrack(songs[idx]);
  }

  void toggleFavorite(String fileName) {
    if (favorites.contains(fileName)) {
      favorites.remove(fileName);
    } else {
      favorites.add(fileName);
    }
    notifyListeners();
  }

  void enablePureStudioAudio() {
    pureStudioAudio = true;
    notifyListeners();
  }

  void cycleSleepTimer() {
    _sleepTimer?.cancel();
    if (sleepMinutesRemaining == null) {
      sleepMinutesRemaining = 15;
    } else if (sleepMinutesRemaining! <= 15) {
      sleepMinutesRemaining = 30;
    } else if (sleepMinutesRemaining! <= 30) {
      sleepMinutesRemaining = 60;
    } else {
      sleepMinutesRemaining = null;
      notifyListeners();
      return;
    }
    _sleepTimer = Timer.periodic(const Duration(minutes: 1), (t) {
      if (sleepMinutesRemaining == null || sleepMinutesRemaining! <= 1) {
        t.cancel();
        sleepMinutesRemaining = null;
        _player.pause();
      } else {
        sleepMinutesRemaining = sleepMinutesRemaining! - 1;
      }
      notifyListeners();
    });
    notifyListeners();
  }

  static String formatDuration(Duration d) {
    final total = d.inSeconds.clamp(0, 35999);
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _vuTimer?.cancel();
    _sleepTimer?.cancel();
    _player.dispose();
    super.dispose();
  }
}
