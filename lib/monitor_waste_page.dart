import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_database/firebase_database.dart';
import 'dashboard.dart';

class MonitorWastePage extends StatefulWidget {
  const MonitorWastePage({super.key});

  @override
  State<MonitorWastePage> createState() => _MonitorWastePageState();
}

class _MonitorWastePageState extends State<MonitorWastePage> {
  String selectedLocation = 'ICbin';
  int selectedWeek = 1;
  int _selectedIndex = 1;
  bool _hasNotification = false;

  final weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

  Map<String, int> _nonBioFullness = {};
  Map<String, int> _recyclableFullness = {};

  Set<String> _nonBioPresentDays = {};
  Set<String> _recyclablePresentDays = {};

  String _predictedNonBioDay = '-';
  String _predictedRecyclableDay = '-';
  bool _loading = true;

  StreamSubscription<DatabaseEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _startListenerFor(selectedLocation);
    _listenToNotifications();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _listenToNotifications() {
    final notifRef = FirebaseDatabase.instance.ref('notifications');
    notifRef.onValue.listen((event) {
      final data = event.snapshot.value as Map?;
      if (data == null) return;

      bool hasUnread = false;
      data.forEach((location, value) {
        if (value is Map) {
          value.forEach((k, notif) {
            if (notif['read'] == false) hasUnread = true;
          });
        }
      });

      setState(() {
        _hasNotification = hasUnread;
      });
    });
  }

  int parseFullness(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is String && v.trim().isNotEmpty) return int.tryParse(v) ?? 0;
    return 0;
  }

  Future<void> _triggerNotification(String location, String binType, String week, String day) async {
    final notifRef = FirebaseDatabase.instance.ref("notifications/$location");
    final message = "$binType bin is FULL ($location, $week/$day)";

    final existing = await notifRef.orderByChild("message").equalTo(message).get();
    if (existing.value != null) return; // already exists

    final pushRef = notifRef.push();
    await pushRef.set({
      "message": message,
      "time": DateTime.now().toIso8601String(),
      "read": false,
    });
  }

  void _checkForFullness(String location, String binType, Map? weekData, String weekName) {
    if (weekData == null) return;
    weekData.forEach((day, dayData) {
      if (dayData == null) return;
      final fullness = parseFullness(dayData['fullness']);
      if (fullness >= 80) {
        _triggerNotification(location, binType, weekName, day.toString());
      }
    });
  }

  void _startListenerFor(String location) {
    _sub?.cancel();
    final dbRef = FirebaseDatabase.instance.ref(location);

    setState(() {
      _loading = true;
      _nonBioFullness = {};
      _recyclableFullness = {};
      _nonBioPresentDays = {};
      _recyclablePresentDays = {};
      _predictedNonBioDay = '-';
      _predictedRecyclableDay = '-';
    });

    _sub = dbRef.onValue.listen((event) {
      final data = event.snapshot.value as Map?;

      _nonBioFullness = {for (var d in weekdays) d: 0};
      _recyclableFullness = {for (var d in weekdays) d: 0};
      _nonBioPresentDays.clear();
      _recyclablePresentDays.clear();

      if (data != null) {
        final nonBioWeek = (data['non-bio']?['week$selectedWeek'] ?? {}) as Map?;
        final recyclableWeek = (data['recyclable']?['week$selectedWeek'] ?? {}) as Map?;

        _checkForFullness(location, "Non-Bio", nonBioWeek, "week$selectedWeek");
        _checkForFullness(location, "Recyclable", recyclableWeek, "week$selectedWeek");

        nonBioWeek?.forEach((day, dayData) {
          if (dayData == null) return;
          final d = day.toString().toLowerCase();
          if (weekdays.contains(d)) {
            _nonBioFullness[d] = parseFullness(dayData['fullness']);
            _nonBioPresentDays.add(d);
          }
        });

        recyclableWeek?.forEach((day, dayData) {
          if (dayData == null) return;
          final d = day.toString().toLowerCase();
          if (weekdays.contains(d)) {
            _recyclableFullness[d] = parseFullness(dayData['fullness']);
            _recyclablePresentDays.add(d);
          }
        });
      }

      _computePredictions();

      setState(() {
        _loading = false;
      });
    });
  }

  void _computePredictions() {
    final weekdaysToCheck = ['mon','tue','wed','thu','fri'];
    String nonBioDay = '-', recDay = '-';

    if (weekdaysToCheck.every((d) => _nonBioPresentDays.contains(d))) {
      String lowest = weekdaysToCheck.first;
      for (var d in weekdaysToCheck) {
        if (_nonBioFullness[d]! < _nonBioFullness[lowest]!) lowest = d;
      }
      nonBioDay = lowest.substring(0,3).toUpperCase();
    }

    if (weekdaysToCheck.every((d) => _recyclablePresentDays.contains(d))) {
      String lowest = weekdaysToCheck.first;
      for (var d in weekdaysToCheck) {
        if (_recyclableFullness[d]! < _recyclableFullness[lowest]!) lowest = d;
      }
      recDay = lowest.substring(0,3).toUpperCase();
    }

    setState(() {
      _predictedNonBioDay = nonBioDay;
      _predictedRecyclableDay = recDay;
    });
  }

  void _onLocationChanged(String newLoc) {
    if (newLoc == selectedLocation) return;
    setState(() {
      selectedLocation = newLoc;
      selectedWeek = 1;
      _loading = true;
      _predictedNonBioDay = '-';
      _predictedRecyclableDay = '-';
    });
    _startListenerFor(newLoc);
  }

  void _onWeekChanged(int week) {
    if (week == selectedWeek) return;
    setState(() {
      selectedWeek = week;
      _loading = true;
      _predictedNonBioDay = '-';
      _predictedRecyclableDay = '-';
    });
    _startListenerFor(selectedLocation);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green.shade700,
        centerTitle: true,
        automaticallyImplyLeading: false, // remove back arrow
        title: const Text(
          "Waste Forecasting",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'logout') {
                // Add your logout logic here
                // Example: Navigator.pushReplacementNamed(context, '/login');
              }
            },
            itemBuilder: (BuildContext context) {
              return [
                const PopupMenuItem(
                  value: 'logout',
                  child: Text('Logout'),
                ),
              ];
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildLocationDropdown(),
                  const SizedBox(height: 12),
                  _buildWeekDropdown(),
                  const SizedBox(height: 20),
                  _buildPredictionsWidget(),
                  const SizedBox(height: 20),
                  _buildForecastLineChart(),
                  const SizedBox(height: 30),
                  _buildBinsGrid(),
                ],
              ),
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.green.shade700,
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          setState(() => _selectedIndex = index);
          if (index == 0) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const DashboardPage()));
          if (index == 2) Navigator.pushReplacementNamed(context, '/notifications');
        },
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          const BottomNavigationBarItem(icon: Icon(Icons.monitor_heart), label: "Monitor"),
          BottomNavigationBarItem(
            icon: Stack(
              children: [
                const Icon(Icons.notifications),
                if (_hasNotification)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            label: "Notification",
          ),
        ],
      ),
    );
  }

  Widget _buildLocationDropdown() {
    final locations = ['ICbin','GADbin'];
    return Row(
      children: [
        const Text("Select Location:", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(width: 12),
        Expanded(
          child: DropdownButton<String>(
            value: selectedLocation,
            isExpanded: true,
            items: locations.map((loc) => DropdownMenuItem(value: loc, child: Text(loc))).toList(),
            onChanged: (value) => value != null ? _onLocationChanged(value) : null,
          ),
        ),
      ],
    );
  }

  Widget _buildWeekDropdown() {
    return Row(
      children: [
        const Text("Select Week:", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(width: 12),
        Expanded(
          child: DropdownButton<int>(
            value: selectedWeek,
            isExpanded: true,
            items: [1,2,3,4].map((w) => DropdownMenuItem(value: w, child: Text("Week $w"))).toList(),
            onChanged: (value) => value != null ? _onWeekChanged(value) : null,
          ),
        ),
      ],
    );
  }

  Widget _buildPredictionsWidget() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Predicted Lowest Waste Days", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          Text("🗓️ Lowest Non-Bio Day: $_predictedNonBioDay"),
          Text("🗓️ Lowest Recyclable Day: $_predictedRecyclableDay"),
        ],
      ),
    );
  }

  Widget _buildForecastLineChart() {
    final recyclableSpots = List.generate(weekdays.length, (i) => FlSpot(i.toDouble(), _recyclableFullness[weekdays[i]]!.toDouble()));
    final nonBioSpots = List.generate(weekdays.length, (i) => FlSpot(i.toDouble(), _nonBioFullness[weekdays[i]]!.toDouble()));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("$selectedLocation Weekly Forecast", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 16),
          SizedBox(
            height: 250,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: 100,
                lineBarsData: [
                  LineChartBarData(spots: recyclableSpots, isCurved: true, color: Colors.green, dotData: FlDotData(show: true), barWidth: 3),
                  LineChartBarData(spots: nonBioSpots, isCurved: true, color: Colors.red, dotData: FlDotData(show: true), barWidth: 3),
                ],
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, interval: 1, getTitlesWidget: (v, meta) {
                    final idx = v.toInt();
                    if (idx < 0 || idx >= weekdays.length) return const SizedBox();
                    return Text(weekdays[idx].substring(0, 3).toUpperCase());
                  })),
                  leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, interval: 10, reservedSize: 30)),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: FlGridData(show: true, horizontalInterval: 10),
                borderData: FlBorderData(show: true),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBinsGrid() {
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 15, crossAxisSpacing: 16),
      children: [
        _buildTrashBin('Non-Bio', _nonBioFullness),
        _buildTrashBin('Recyclable', _recyclableFullness),
      ],
    );
  }

  Widget _buildTrashBin(String name, Map<String,int> levels) {
    int level = levels.isNotEmpty ? levels.values.reduce((a,b)=>a>b?a:b) : 0;
    Color fillColor = level>=80 ? Colors.red : (level>=50 ? Colors.orange : Colors.green);

    return Column(
      children: [
        Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Container(width: 70, height: 120, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.black54, width: 2))),
            Container(width: 70, height: 1.1*level, decoration: BoxDecoration(color: fillColor, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(6)))),
          ],
        ),
        const SizedBox(height: 8),
        Text("$level% full", style: TextStyle(color: fillColor, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
