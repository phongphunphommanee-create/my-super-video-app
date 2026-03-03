import 'package:flutter/material.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:video_player/video_player.dart';
import 'package:hive_flutter/hive_flutter.dart';

// ============================================================
// MODEL
// ============================================================
class SavedVideo {
  final String id;
  final String title;
  final String author;
  final String duration;
  final String thumbnailUrl;

  SavedVideo({
    required this.id,
    required this.title,
    required this.author,
    required this.duration,
    required this.thumbnailUrl,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'author': author,
        'duration': duration,
        'thumbnailUrl': thumbnailUrl,
      };

  factory SavedVideo.fromMap(Map map) => SavedVideo(
        id: map['id'],
        title: map['title'],
        author: map['author'],
        duration: map['duration'],
        thumbnailUrl: map['thumbnailUrl'],
      );
}

// ============================================================
// MAIN
// ============================================================
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox('videos'); // ✅ เปิด box สำหรับเก็บวิดีโอ
  runApp(MaterialApp(
    home: MySuperApp(),
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.redAccent),
    ),
  ));
}

// ============================================================
// HOME SCREEN
// ============================================================
class MySuperApp extends StatefulWidget {
  @override
  _MySuperAppState createState() => _MySuperAppState();
}

class _MySuperAppState extends State<MySuperApp> {
  final TextEditingController _urlController = TextEditingController();
  final yt = YoutubeExplode();
  final _box = Hive.box('videos');
  List<SavedVideo> _savedVideos = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSavedVideos(); // ✅ โหลดวิดีโอที่บันทึกไว้ตอนเปิดแอป
  }

  void _loadSavedVideos() {
    final raw = _box.get('list', defaultValue: []);
    setState(() {
      _savedVideos = (raw as List)
          .map((e) => SavedVideo.fromMap(Map.from(e)))
          .toList();
    });
  }

  Future<void> _saveToHive() async {
    await _box.put('list', _savedVideos.map((v) => v.toMap()).toList());
  }

  Future<void> _addVideo(String url) async {
    if (url.isEmpty) return;

    Uri uri = Uri.parse(url);
    Map<String, String> params = Map.from(uri.queryParameters)..remove('si');
    String cleanUrl =
        uri.replace(queryParameters: params.isEmpty ? null : params).toString();

    setState(() => _isLoading = true);
    try {
      var video = await yt.videos.get(cleanUrl);

      // ✅ เช็คว่ามีซ้ำหรือยัง
      if (_savedVideos.any((v) => v.id == video.id.value)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('วิดีโอนี้มีอยู่แล้วค่ะ!')),
        );
        return;
      }

      final saved = SavedVideo(
        id: video.id.value,
        title: video.title,
        author: video.author,
        duration: video.duration.toString(),
        thumbnailUrl: video.thumbnails.highResUrl,
      );

      setState(() {
        _savedVideos.add(saved);
        _urlController.clear();
      });

      await _saveToHive(); // ✅ บันทึกลง Hive ทันที

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('เพิ่มวิดีโอสำเร็จแล้วค่ะ!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('พังเพราะ: $e'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 5),
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteVideo(int index) async {
    setState(() => _savedVideos.removeAt(index));
    await _saveToHive(); // ✅ บันทึกหลังลบ
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('My Super Video App',
            style: TextStyle(
                color: Colors.redAccent, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Input Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _urlController,
                    decoration: InputDecoration(
                      hintText: 'วางลิงก์ YouTube ที่นี่...',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                SizedBox(width: 10),
                IconButton(
                  icon: _isLoading
                      ? SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(Icons.add_circle,
                          color: Colors.redAccent, size: 40),
                  onPressed: () => _addVideo(_urlController.text),
                )
              ],
            ),
          ),

          // Video Count
          if (_savedVideos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('${_savedVideos.length} วิดีโอที่บันทึกไว้',
                    style: TextStyle(color: Colors.grey)),
              ),
            ),

          // List
          Expanded(
            child: _savedVideos.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.video_library_outlined,
                            size: 64, color: Colors.grey[300]),
                        SizedBox(height: 12),
                        Text('ยังไม่มีวิดีโอที่บันทึกไว้',
                            style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: _savedVideos.length,
                    itemBuilder: (context, index) {
                      var video = _savedVideos[index];
                      return Dismissible(
                        // ✅ ลบด้วยการ swipe ซ้าย
                        key: Key(video.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: EdgeInsets.only(right: 20),
                          child: Icon(Icons.delete, color: Colors.white),
                        ),
                        onDismissed: (_) => _deleteVideo(index),
                        child: Card(
                          margin: EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          child: Column(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(12)),
                                child: Image.network(video.thumbnailUrl,
                                    fit: BoxFit.cover),
                              ),
                              ListTile(
                                title: Text(video.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                subtitle:
                                    Text('${video.author} • ${video.duration}'),
                                trailing: Icon(Icons.play_circle_fill,
                                    color: Colors.redAccent, size: 36),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => VideoPlayScreen(
                                          videoId: video.id),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PLAY SCREEN
// ============================================================
class VideoPlayScreen extends StatefulWidget {
  final String videoId;
  VideoPlayScreen({required this.videoId});

  @override
  _VideoPlayScreenState createState() => _VideoPlayScreenState();
}

class _VideoPlayScreenState extends State<VideoPlayScreen> {
  final yt = YoutubeExplode();
  VideoPlayerController? _controller;
  List<MuxedStreamInfo> _qualities = [];
  MuxedStreamInfo? _selectedQuality;
  bool _isLoading = true;
  bool _showControls = true;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _loadQualities();
  }

  Future<void> _loadQualities() async {
    try {
      var manifest =
          await yt.videos.streamsClient.getManifest(widget.videoId);
      setState(() {
        _qualities = manifest.muxed.sortByVideoQuality().reversed.toList();
        _selectedQuality = _qualities.first;
      });
      await _initPlayer(_selectedQuality!.url.toString());
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _initPlayer(String url) async {
    setState(() => _isLoading = true);
    await _controller?.dispose();

    _controller = VideoPlayerController.networkUrl(Uri.parse(url));
    await _controller!.initialize();

    _controller!.addListener(() {
      if (mounted) {
        setState(() {
          _position = _controller!.value.position;
          _duration = _controller!.value.duration;
        });
      }
    });

    await _controller!.play();
    setState(() => _isLoading = false);
  }

  Future<void> _changeQuality(MuxedStreamInfo quality) async {
    final position = _controller?.value.position ?? Duration.zero;
    setState(() => _selectedQuality = quality);
    await _initPlayer(quality.url.toString());
    await _controller?.seekTo(position);
    await _controller?.play();
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  void dispose() {
    _controller?.dispose();
    yt.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: IconThemeData(color: Colors.white),
        actions: [
          // ✅ เลือก Quality
          if (_qualities.isNotEmpty)
            PopupMenuButton<MuxedStreamInfo>(
              icon: Icon(Icons.hd, color: Colors.white),
              color: Colors.grey[900],
              onSelected: _changeQuality,
              itemBuilder: (context) => _qualities.map((q) {
                final isSelected = q == _selectedQuality;
                final label = q.videoQuality
                    .toString()
                    .replaceAll('VideoQuality.', '');
                return PopupMenuItem(
                  value: q,
                  child: Row(
                    children: [
                      Icon(
                        isSelected ? Icons.check : Icons.circle_outlined,
                        color: isSelected ? Colors.redAccent : Colors.grey,
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Text(label,
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal)),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: Colors.white))
          : GestureDetector(
              onTap: () =>
                  setState(() => _showControls = !_showControls),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Player
                  Center(
                    child: AspectRatio(
                      aspectRatio: _controller!.value.aspectRatio,
                      child: VideoPlayer(_controller!),
                    ),
                  ),

                  // Controls Overlay
                  if (_showControls)
                    Container(
                      color: Colors.black45,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // Play/Pause + Seek
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // ย้อนหลัง 10 วิ
                              IconButton(
                                icon: Icon(Icons.replay_10,
                                    color: Colors.white, size: 36),
                                onPressed: () => _controller?.seekTo(
                                    _position - Duration(seconds: 10)),
                              ),
                              // Play/Pause
                              IconButton(
                                icon: Icon(
                                  _controller!.value.isPlaying
                                      ? Icons.pause_circle_filled
                                      : Icons.play_circle_filled,
                                  color: Colors.white,
                                  size: 56,
                                ),
                                onPressed: () => setState(() {
                                  _controller!.value.isPlaying
                                      ? _controller!.pause()
                                      : _controller!.play();
                                }),
                              ),
                              // ข้ามไป 10 วิ
                              IconButton(
                                icon: Icon(Icons.forward_10,
                                    color: Colors.white, size: 36),
                                onPressed: () => _controller?.seekTo(
                                    _position + Duration(seconds: 10)),
                              ),
                            ],
                          ),

                          // Progress Bar
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Text(_formatDuration(_position),
                                    style: TextStyle(
                                        color: Colors.white, fontSize: 12)),
                                Expanded(
                                  child: Slider(
                                    value: _position.inSeconds
                                        .toDouble()
                                        .clamp(
                                            0,
                                            _duration.inSeconds
                                                .toDouble()),
                                    min: 0,
                                    max: _duration.inSeconds
                                        .toDouble()
                                        .clamp(1, double.infinity),
                                    activeColor: Colors.redAccent,
                                    inactiveColor: Colors.white30,
                                    onChanged: (val) => _controller?.seekTo(
                                        Duration(seconds: val.toInt())),
                                  ),
                                ),
                                Text(_formatDuration(_duration),
                                    style: TextStyle(
                                        color: Colors.white, fontSize: 12)),
                              ],
                            ),
                          ),
                          SizedBox(height: 16),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}