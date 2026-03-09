import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'dashboard.dart';
import 'monitor_waste_page.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  int _selectedIndex = 2;

  final List<Map<String, dynamic>> _notifications = [];
  final List<String> locations = ["ICbin", "GADbin"];

  final List<StreamSubscription<DatabaseEvent>> _subscriptions = [];

  // Track which bins were already notified, key format: location-binType-week-day
  final Map<String, bool> _notifiedBins = {};

  @override
  void initState() {
    super.initState();
    for (var loc in locations) {
      _monitorBins(loc);
    }
  }

  void _monitorBins(String location) {
    final dbRef = FirebaseDatabase.instance.ref(location);

    final sub = dbRef.onValue.listen((event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;

      if (data == null) return;

      ["non-bio", "recyclable"].forEach((binType) {
        final binData = data[binType] as Map<dynamic, dynamic>? ?? {};

        binData.forEach((week, weekData) {
          final days = weekData as Map<dynamic, dynamic>? ?? {};

          days.forEach((day, dayData) {
            final fullness = dayData['fullness'] ?? 0;
            final key = "$location-$binType-$week-$day";

            if (fullness >= 80) {
              // Add notification if not already present
              if (!(_notifiedBins[key] ?? false)) {
                _addNotification(binType, location, week.toString(), day.toString(), key);
                _notifiedBins[key] = true;
              }
            } else {
              // Remove notification if fullness drops below 80
              if (_notifiedBins[key] == true) {
                _removeNotification(key);
              }
              _notifiedBins[key] = false;
            }
          });
        });
      });
    });

    _subscriptions.add(sub);
  }

  void _addNotification(String binType, String location, String week, String day, String key) {
    final binName = binType == "non-bio" ? "Non-biodegradable" : "Recyclable";
    final message = "$binName Bin is Full ($location, Week $week, $day)";

    if (!_notifications.any((n) => n["key"] == key)) {
      setState(() {
        _notifications.insert(0, {
          "key": key,
          "location": location,
          "binType": binType,
          "week": week,
          "day": day,
          "message": message,
          "time": DateTime.now().toIso8601String(),
          "read": false,
        });
      });
    }
  }

  void _removeNotification(String key) {
    setState(() {
      _notifications.removeWhere((n) => n["key"] == key);
    });
  }

  void _markAsRead(Map<String, dynamic> notif) {
    setState(() {
      notif["read"] = true;
    });
  }

  @override
  void dispose() {
    for (var sub in _subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green.shade700,
        centerTitle: true,
        title: const Text(
          "Notifications",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: _notifications.isEmpty
          ? const Center(
              child: Text(
                "No notifications yet",
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(10),
              itemCount: _notifications.length,
              itemBuilder: (context, index) {
                final notif = _notifications[index];
                final isRead = notif["read"] ?? false;

                return Card(
                  elevation: 3,
                  color: isRead ? Colors.grey[300] : Colors.white,
                  child: ListTile(
                    leading: const Icon(Icons.warning, color: Colors.red),
                    title: Text(notif["message"]),
                    subtitle: Text(notif["time"].toString().substring(0, 19)),
                    onTap: () => _markAsRead(notif),
                  ),
                );
              },
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.green.shade700,
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          if (index == 0) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const DashboardPage()),
            );
          } else if (index == 1) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const MonitorWastePage()),
            );
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.monitor), label: "Monitor"),
          BottomNavigationBarItem(icon: Icon(Icons.notifications), label: "Notifications"),
        ],
      ),
    );
  }
}
