import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_database/firebase_database.dart';
import 'monitor_waste_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _selectedIndex = 0;
  bool _loading = true;
  int _recyclableCount = 0;
  int _nonBioCount = 0;
  bool _hasNotification = false;

  Map<int, double> monthlyRecyclable = {};
  Map<int, double> monthlyNonBio = {};

  int get _totalCount => _recyclableCount + _nonBioCount;

  @override
  void initState() {
    super.initState();
    _listenToFirebase();
    _listenToNotifications();
  }

  void _listenToFirebase() {
    final dbRef = FirebaseDatabase.instance.ref('wasteItems');

    dbRef.onValue.listen((event) {
      final data = event.snapshot.value as Map?;
      if (data == null) return;

      Map<int, double> rec = {};
      Map<int, double> nonBio = {};

      // Recyclable
      if (data['recyclable'] != null && data['recyclable'] is Map) {
        final recData = data['recyclable'] as Map;
        final count = (recData['count'] ?? 0).toDouble();
        final tsString = recData['timestamp'] as String?;
        DateTime date = tsString != null ? DateTime.parse(tsString) : DateTime.now();
        rec[date.month] = count;
        _recyclableCount = count.toInt();
      }

      // Non-Biodegradable
      if (data['non_bio'] != null && data['non_bio'] is Map) {
        final nonData = data['non_bio'] as Map;
        final count = (nonData['count'] ?? 0).toDouble();
        final tsString = nonData['timestamp'] as String?;
        DateTime date = tsString != null ? DateTime.parse(tsString) : DateTime.now();
        nonBio[date.month] = count;
        _nonBioCount = count.toInt();
      }

      setState(() {
        monthlyRecyclable = rec;
        monthlyNonBio = nonBio;
        _loading = false;
      });
    });
  }

  void _listenToNotifications() {
    final notifRef = FirebaseDatabase.instance.ref('notifications');
    notifRef.onValue.listen((event) {
      final data = event.snapshot.value as Map?;
      if (data == null) return;

      bool hasUnread = false;
      data.forEach((key, value) {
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

  List<BarChartGroupData> buildMonthlyBars() {
    return List.generate(12, (i) {
      final month = i + 1;
      final rec = monthlyRecyclable[month] ?? 0;
      final nonbio = monthlyNonBio[month] ?? 0;

      return BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(toY: rec, color: Colors.green.shade700, width: 10),
          BarChartRodData(toY: nonbio, color: Colors.red.shade700, width: 10),
        ],
      );
    });
  }

  void _handleMenuSelection(String value) {
    if (value == 'logout') {
      // Add your logout logic here
      // Example: Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFD8E9D1),
      appBar: AppBar(
        backgroundColor: const Color(0xFFD8E9D1),
        automaticallyImplyLeading: false, // remove back arrow
        title: const Text(
          'Dashboard',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            onSelected: _handleMenuSelection,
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildWasteCard(
                    title: 'Recyclable Waste',
                    value: _loading ? '...' : '$_recyclableCount',
                    icon: Icons.recycling,
                    color: Colors.green.shade700,
                    bgColor: Colors.green.shade100,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildWasteCard(
                    title: 'Non-Biodegradable',
                    value: _loading ? '...' : '$_nonBioCount',
                    icon: Icons.delete,
                    color: Colors.red.shade700,
                    bgColor: Colors.red.shade100,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildWasteCard(
                    title: 'Overall Waste',
                    value: _loading ? '...' : '$_totalCount',
                    icon: Icons.calculate,
                    color: Colors.blue.shade700,
                    bgColor: Colors.blue.shade100,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              "Monthly Waste Summary",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Container(
              height: 280,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  barGroups: buildMonthlyBars(),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          const months = [
                            "Jan","Feb","Mar","Apr","May","Jun",
                            "Jul","Aug","Sep","Oct","Nov","Dec"
                          ];
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(months[value.toInt()]),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.green.shade700,
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          setState(() => _selectedIndex = index);
          if (index == 1) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const MonitorWastePage()),
            );
          } else if (index == 2) {
            Navigator.pushReplacementNamed(context, '/notifications');
          }
        },
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          const BottomNavigationBarItem(icon: Icon(Icons.monitor_heart), label: 'Monitor'),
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
                      decoration: BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            label: 'Notification',
          ),
        ],
      ),
    );
  }

  static Widget _buildWasteCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: color),
          const SizedBox(height: 8),
          Text(title,
              style: TextStyle(fontSize: 14, color: color, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
