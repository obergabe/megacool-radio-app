import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:convert';
import 'dart:async';

void main() {
  runApp(WebradioApp());
}

class WebradioApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MegaCool Rádió',
      theme: ThemeData(
        primarySwatch: Colors.orange,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: RadioHomePage(),
    );
  }
}

class RadioHomePage extends StatefulWidget {
  @override
  _RadioHomePageState createState() => _RadioHomePageState();
}

class _RadioHomePageState extends State<RadioHomePage> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  bool _isPrepared = false;
  bool _isUserPaused = false;
  double _volume = 0.5;
  
  String _currentTime = '';
  String _currentDate = '';
  String _currentShow = '🎵 Non-stop zene';
  String _searchResults = "ℹ️ Írd be a műsorvezető nevét...";
  String _scheduleText = "⏳ Műsorterv betöltése...";
  
  List<RadioEvent> _eventList = [];
  Timer? _dateTimeTimer;
  Timer? _currentShowTimer;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  void _initializeApp() {
    _startDateTimeUpdater();
    _loadSchedule();
    _startCurrentShowUpdater();
    _setupAudioPlayer();
  }

  void _startDateTimeUpdater() {
    _updateDateTime();
    _dateTimeTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      _updateDateTime();
    });
  }

  String _getMonthName(int month) {
    final months = ['jan', 'feb', 'márc', 'ápr', 'máj', 'jún', 'júl', 'aug', 'szept', 'okt', 'nov', 'dec'];
    return months[month - 1];
  }

  String _getDayName(int weekday) {
    final days = ['hétfő', 'kedd', 'szerda', 'csütörtök', 'péntek', 'szombat', 'vasárnap'];
    return days[weekday - 1];
  }

  void _updateDateTime() {
    final now = DateTime.now();
    setState(() {
      _currentTime = DateFormat('HH:mm:ss').format(now);
      
      // JAVÍTOTT MAGYAR DÁTUM FORMÁZÁS
      _currentDate = "${now.day}. ${_getMonthName(now.month)}., ${_getDayName(now.weekday)}";
    });
  }

  void _startCurrentShowUpdater() {
    _currentShowTimer = Timer.periodic(Duration(seconds: 15), (timer) {
      _updateCurrentShow();
    });
  }

  Future<void> _updateCurrentShow() async {
    try {
      final response = await http.get(
        Uri.parse('https://megacool-radio-api.obergabe.workers.dev/')
      ).timeout(Duration(seconds: 8));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        final artist = json['artist'] ?? 'Ismeretlen';
        final title = json['title'] ?? 'Non-stop zene';

        setState(() {
          if (artist == 'Ismeretlen' && title == 'Non-stop zene') {
            _currentShow = '🎵 Non-stop zene';
          } else {
            _currentShow = '🎵 $artist\n📀 $title';
          }
        });
      }
    } catch (e) {
      setState(() {
        _currentShow = '🎵 Non-stop zene';
      });
    }
  }

  Future<void> _loadSchedule() async {
    try {
      // Egyszerűsített műsorútvonal - a valós API helyett
      await Future.delayed(Duration(seconds: 2));
      
      _eventList.clear();
      _eventList.addAll([
        RadioEvent(
          summary: "Reggeli műsor Gabe Ellel",
          startTime: "08:00",
          endTime: "10:00",
          location: "Studio A"
        ),
        RadioEvent(
          summary: "Déli zóna Dj. Thiel",
          startTime: "12:00", 
          endTime: "14:00",
          location: "Studio B"
        ),
        RadioEvent(
          summary: "Esti mix",
          startTime: "18:00",
          endTime: "20:00", 
          location: "Studio A"
        ),
      ]);

      _updateScheduleUI();
    } catch (e) {
      setState(() {
        _scheduleText = '❌ Műsorterv betöltése sikertelen';
      });
    }
  }

  void _updateScheduleUI() {
    if (_eventList.isEmpty) {
      setState(() {
        _scheduleText = "ℹ️ Ma nincs élő műsor\n\n📻 Non-stop zene megy!";
      });
      return;
    }

    final scheduleBuilder = StringBuffer();
    
    for (final event in _eventList) {
      scheduleBuilder.write("🎵 ${event.summary}\n");
      scheduleBuilder.write("🕒 ${event.startTime} - ${event.endTime}\n\n");
    }

    setState(() {
      _scheduleText = scheduleBuilder.toString();
    });
  }

  void _setupAudioPlayer() {
    _audioPlayer.setReleaseMode(ReleaseMode.stop);
    
    _audioPlayer.onPlayerStateChanged.listen((state) {
      setState(() {
        _isPlaying = state == PlayerState.playing;
      });
    });

    _playStream();
  }

  Future<void> _playStream() async {
    try {
      await _audioPlayer.setSourceUrl('https://a5.asurahosting.com:7880/radio.mp3');
      setState(() {
        _isPrepared = true;
      });
    } catch (e) {
      print('Hiba a stream betöltésében: $e');
      // Automatikus újrapróbálkozás
      Future.delayed(Duration(seconds: 3), _playStream);
    }
  }

  void _togglePlayPause() {
    if (!_isPrepared) return;

    setState(() {
      _isUserPaused = !_isUserPaused;
    });

    if (_isUserPaused) {
      _audioPlayer.pause();
    } else {
      _audioPlayer.resume();
    }
  }

  void _performSearch() {
    final searchQuery = _searchController.text.trim();
    if (searchQuery.isEmpty) {
      setState(() {
        _searchResults = "ℹ️ Írd be a műsorvezető nevét...\n\n💡 Példák: Gabe Elan, Dj. Thiel";
      });
      return;
    }

    final results = _eventList.where((event) => 
      event.summary.toLowerCase().contains(searchQuery.toLowerCase())
    ).toList();

    if (results.isNotEmpty) {
      final resultText = StringBuffer();
      resultText.write("🔍 Keresési eredmények '$searchQuery':\n\n");
      
      for (final event in results) {
        resultText.write("🎵 ${event.summary}\n");
        resultText.write("🕒 ${event.startTime} - ${event.endTime}\n");
        resultText.write("🌐 ${event.location}\n\n");
      }
      
      setState(() {
        _searchResults = resultText.toString();
      });
    } else {
      setState(() {
        _searchResults = "❌ Nincs találat '$searchQuery' névre\n\n💡 Próbáld: Gabe Elan vagy Dj. Thiel";
      });
    }
  }

  Future<void> _launchWebsite() async {
    final url = 'https://www.megacoolradio.hu';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    }
  }

  Future<void> _launchChat() async {
    final url = 'https://www.megacoolradio.hu/chat#page-zones__main-widgets__68f0c48452461';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    }
  }

  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _dateTimeTimer?.cancel();
    _currentShowTimer?.cancel();
    _audioPlayer.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1E3A5F),
              Color(0xFF0D1B2A),
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                // COPYRIGHT ÉS LOGÓ
                _buildHeaderSection(),
                SizedBox(height: 15),
                
                // IDŐ ÉS DÁTUM
                _buildTimeDateSection(),
                SizedBox(height: 15),
                
                // MOST MEGY
                _buildCurrentShowSection(),
                SizedBox(height: 15),
                
                // HANGERŐSZABÁLYZÓ
                _buildVolumeSection(),
                SizedBox(height: 15),
                
                // FŐ GOMB
                _buildPlayButton(),
                SizedBox(height: 20),
                
                // KERESÉS
                _buildSearchSection(),
                SizedBox(height: 15),
                
                // MŰSORTERV
                _buildScheduleSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSection() {
    return Column(
      children: [
        Text(
          "All rights reserved © 2025 Gabe Elan",
          style: TextStyle(
            color: Color(0xFFE3F2FD),
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 8),
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: Colors.white24,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(Icons.radio, size: 50, color: Colors.white),
        ),
        SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildLinkButton("🌐 Weboldal", _launchWebsite),
            SizedBox(width: 8),
            _buildLinkButton("💬 Csevegő", _launchChat),
          ],
        ),
      ],
    );
  }

  Widget _buildLinkButton(String text, Function onTap) {
    return GestureDetector(
      onTap: () => onTap(),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.3),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildTimeDateSection() {
    return _buildGlassCard(
      Column(
        children: [
          Text(
            "🕒 IDŐ",
            style: TextStyle(
              color: Color(0xFFE3F2FD),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            _currentTime,
            style: TextStyle(
              color: Color(0xFFFF6B35),
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 5),
          Text(
            _currentDate,
            style: TextStyle(
              color: Color(0xFFE3F2FD),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentShowSection() {
    return _buildGlassCard(
      Column(
        children: [
          Text(
            "🎵 Most megy:",
            style: TextStyle(
              color: Color(0xFFE3F2FD),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _currentShow,
              style: TextStyle(
                color: Color(0xFFFF6B35),
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVolumeSection() {
    return _buildGlassCard(
      Row(
        children: [
          Text(
            "🔊",
            style: TextStyle(fontSize: 16, color: Color(0xFFE3F2FD)),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Slider(
              value: _volume,
              onChanged: (value) {
                setState(() {
                  _volume = value;
                });
                _audioPlayer.setVolume(value);
              },
              activeColor: Color(0xFFFF6B35),
              inactiveColor: Colors.white30,
            ),
          ),
          SizedBox(width: 10),
          Text(
            "${(_volume * 100).round()}%",
            style: TextStyle(
              color: Color(0xFFFF6B35),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayButton() {
    return Container(
      width: 200,
      height: 80,
      child: ElevatedButton(
        onPressed: _isPrepared ? _togglePlayPause : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: Color(0xFFFF6B35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(40),
          ),
        ),
        child: Text(
          _isUserPaused ? "🎵 START" : "⏸️ SZÜNET",
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchSection() {
    return _buildGlassCard(
      Column(
        children: [
          Text(
            "🔍 MŰSORKERESŐ",
            style: TextStyle(
              color: Color(0xFFE3F2FD),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 45,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: "Műsorvezető neve...",
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 15),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 8),
              Container(
                width: 45,
                height: 45,
                child: ElevatedButton(
                  onPressed: _performSearch,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFFFF6B35),
                    shape: CircleBorder(),
                    padding: EdgeInsets.zero,
                  ),
                  child: Text("🔍", style: TextStyle(fontSize: 16)),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _searchResults,
              style: TextStyle(
                color: Color(0xFFE3F2FD),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleSection() {
    return _buildGlassCard(
      Column(
        children: [
          Text(
            "📅 MAI MŰSOROK",
            style: TextStyle(
              color: Color(0xFFE3F2FD),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _scheduleText,
              style: TextStyle(
                color: Color(0xFFFF6B35),
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassCard(Widget child) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: child,
    );
  }
}

class RadioEvent {
  final String summary;
  final String startTime;
  final String endTime;
  final String location;

  RadioEvent({
    required this.summary,
    required this.startTime,
    required this.endTime,
    required this.location,
  });
}