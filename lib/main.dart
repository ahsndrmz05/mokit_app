import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vibration/vibration.dart';

// ---------------------------------------------------------------------------
// 1. DATA MODELS & SHARED IN-MEMORY STORE
// ---------------------------------------------------------------------------

class TeacherAccount {
  String id;
  String name;
  String email;
  String password;
  String classSection; // e.g., "3-A", "4-A"
  int spikesHandled;
  int escalationsSent;
  DateTime? lastSpikeAt;

  TeacherAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.classSection,
    this.spikesHandled = 0,
    this.escalationsSent = 0,
    this.lastSpikeAt,
  });
}

class PrincipalAlert {
  final String id;
  final String teacherName;
  final String classSection;
  final String message;
  final int peakDba;
  final DateTime timestamp;
  bool resolved;

  PrincipalAlert({
    required this.id,
    required this.teacherName,
    required this.classSection,
    required this.message,
    required this.peakDba,
    required this.timestamp,
    this.resolved = false,
  });
}

/// Shared state connecting Teacher Sessions and the Admin (Principal) Portal.
class MokitStore extends ChangeNotifier {
  MokitStore._();
  static final MokitStore instance = MokitStore._();

  final List<TeacherAccount> teachers = [
    TeacherAccount(
      id: 't1',
      name: 'Ayşe Yılmaz',
      email: 'teacher@gmail.com',
      password: '123456',
      classSection: '4-A',
      spikesHandled: 4,
      escalationsSent: 0,
      lastSpikeAt: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    TeacherAccount(
      id: 't2',
      name: 'Ahsen Durmaz',
      email: 'ahsen@gmail.com',
      password: 'NE392G',
      classSection: '3-A',
      spikesHandled: 2,
      escalationsSent: 0,
      lastSpikeAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];

  final List<PrincipalAlert> principalAlerts = [];

  TeacherAccount? findByEmail(String email) {
    final normalized = email.trim().toLowerCase();
    for (final t in teachers) {
      if (t.email.toLowerCase() == normalized) return t;
    }
    return null;
  }

  void addTeacher({
    required String name,
    required String email,
    required String password,
    required String classSection,
  }) {
    teachers.add(
      TeacherAccount(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name.trim(),
        email: email.trim().toLowerCase(),
        password: password.trim(),
        classSection: classSection.trim().toUpperCase(),
      ),
    );
    notifyListeners();
  }

  void updateTeacher({
    required String id,
    required String name,
    required String email,
    required String password,
    required String classSection,
  }) {
    final index = teachers.indexWhere((t) => t.id == id);
    if (index == -1) return;
    teachers[index]
      ..name = name.trim()
      ..email = email.trim().toLowerCase()
      ..password = password.trim()
      ..classSection = classSection.trim().toUpperCase();
    notifyListeners();
  }

  void updateClassSection(String id, String newSection) {
    final index = teachers.indexWhere((t) => t.id == id);
    if (index == -1) return;
    teachers[index].classSection = newSection.trim().toUpperCase();
    notifyListeners();
  }

  void deleteTeacher(String id) {
    teachers.removeWhere((t) => t.id == id);
    notifyListeners();
  }

  void recordSpike(String teacherId) {
    final index = teachers.indexWhere((t) => t.id == teacherId);
    if (index == -1) return;
    teachers[index]
      ..spikesHandled += 1
      ..lastSpikeAt = DateTime.now();
    notifyListeners();
  }

  PrincipalAlert sendPrincipalAlert({
    required TeacherAccount teacher,
    required int peakDba,
  }) {
    final msg =
        'There is a sound spike for sensitive children, immediately take the children out of the ${teacher.classSection} class';
    final alert = PrincipalAlert(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      teacherName: teacher.name,
      classSection: teacher.classSection,
      message: msg,
      peakDba: peakDba,
      timestamp: DateTime.now(),
    );
    principalAlerts.insert(0, alert);
    teacher.escalationsSent += 1;
    notifyListeners();
    return alert;
  }

  void toggleAlertResolved(String alertId) {
    final index = principalAlerts.indexWhere((a) => a.id == alertId);
    if (index == -1) return;
    principalAlerts[index].resolved = !principalAlerts[index].resolved;
    notifyListeners();
  }

  int get totalSpikesHandled =>
      teachers.fold(0, (sum, t) => sum + t.spikesHandled);

  int get totalEscalations =>
      teachers.fold(0, (sum, t) => sum + t.escalationsSent);

  int get unresolvedAlertCount =>
      principalAlerts.where((a) => !a.resolved).length;
}

// ---------------------------------------------------------------------------
// 2. NOTIFICATION & HAPTIC SERVICE
// ---------------------------------------------------------------------------

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> initNotifications() async {
  const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
  const initSettings = InitializationSettings(android: androidSettings);
  await flutterLocalNotificationsPlugin.initialize(initSettings);

  final androidPlugin = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
  await androidPlugin?.requestNotificationsPermission();
}

Future<void> triggerTeacherSilentSpikeNotification(int dba) async {
  final hasVibrator = await Vibration.hasVibrator() ?? false;
  if (hasVibrator) {
    Vibration.vibrate(pattern: [0, 350, 150, 350]);
  }

  const androidDetails = AndroidNotificationDetails(
    'mokit_silent_channel',
    'MOKİT Silent Classroom Alerts',
    channelDescription: 'Soundless teacher alerts when noise exceeds threshold',
    importance: Importance.max,
    priority: Priority.high,
    playSound: false,
    enableVibration: true,
  );

  await flutterLocalNotificationsPlugin.show(
    1001,
    'MOKİT Noise Threshold Exceeded ($dba dBA)',
    'Classroom noise level rose above your configured limit.',
    const NotificationDetails(android: androidDetails),
  );
}

Future<void> triggerPrincipalEscalationNotification(
  String classSection,
  String message,
) async {
  final hasVibrator = await Vibration.hasVibrator() ?? false;
  if (hasVibrator) {
    // Urgent triple-pulse vibration for principal escalation
    Vibration.vibrate(pattern: [0, 400, 120, 400, 120, 400]);
  }

  const androidDetails = AndroidNotificationDetails(
    'mokit_principal_channel',
    'MOKİT Principal Assistance Alerts',
    channelDescription:
        'Urgent notifications requesting the principal to assist a classroom',
    importance: Importance.max,
    priority: Priority.max,
    playSound: true,
    enableVibration: true,
    styleInformation: BigTextStyleInformation(''),
  );

  await flutterLocalNotificationsPlugin.show(
    2001 + DateTime.now().millisecondsSinceEpoch % 1000,
    'URGENT: Class $classSection Needs Assistance',
    message,
    const NotificationDetails(android: androidDetails),
  );
}

// ---------------------------------------------------------------------------
// 3. APP ENTRY POINT & THEME
// ---------------------------------------------------------------------------

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initNotifications();
  runApp(const MokitApp());
}

const Color kTeal = Color(0xFF00897B);
const Color kSkyBlue = Color(0xFF0288D1);
const Color kBgColor = Color(0xFFF4F9F9);
const Color kDanger = Color(0xFFD32F2F);

class MokitApp extends StatelessWidget {
  const MokitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MOKİT Classroom',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kTeal,
          primary: kTeal,
          secondary: kSkyBlue,
        ),
        scaffoldBackgroundColor: kBgColor,
      ),
      home: const LoginScreen(),
    );
  }
}

String _formatTime(DateTime dt) {
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

String _generatePassword({int length = 6}) {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final rng = Random.secure();
  return List.generate(length, (_) => chars[rng.nextInt(chars.length)]).join();
}

// ---------------------------------------------------------------------------
// 4. LOGIN SCREEN
// ---------------------------------------------------------------------------

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;

  void _fillAdmin() {
    _emailController.text = 'admin@gmail.com';
    _passwordController.text = 'admin123';
    setState(() => _error = null);
  }

  void _fillTeacher() {
    final store = MokitStore.instance;
    if (store.teachers.isNotEmpty) {
      _emailController.text = store.teachers.first.email;
      _passwordController.text = store.teachers.first.password;
    } else {
      _emailController.text = 'teacher@gmail.com';
      _passwordController.text = '123456';
    }
    setState(() => _error = null);
  }

  void _signIn() {
    final email = _emailController.text.trim().toLowerCase();
    final pass = _passwordController.text.trim();

    if (email == 'admin@gmail.com' && pass == 'admin123') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AdminPortalScreen()),
      );
      return;
    }

    final teacher = MokitStore.instance.findByEmail(email);
    if (teacher != null && teacher.password == pass) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => TeacherDashboardScreen(teacherId: teacher.id),
        ),
      );
      return;
    }

    setState(() => _error = 'Invalid email or password.');
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: kTeal.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.graphic_eq_rounded,
                          color: kTeal,
                          size: 36,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'MOKİT Classroom',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Sensory-Safe Acoustic Monitor',
                        style: TextStyle(fontSize: 13, color: Colors.black54),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Email Address',
                          prefixIcon: const Icon(Icons.email_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _passwordController,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          style: const TextStyle(color: kDanger, fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          onPressed: _signIn,
                          style: FilledButton.styleFrom(
                            backgroundColor: kTeal,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Sign In',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Quick Demo Login',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        children: [
                          ActionChip(
                            label: const Text('Admin Login'),
                            avatar: const Icon(Icons.admin_panel_settings, size: 18),
                            onPressed: _fillAdmin,
                          ),
                          ActionChip(
                            label: const Text('Teacher Login'),
                            avatar: const Icon(Icons.school, size: 18),
                            onPressed: _fillTeacher,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 5. ADMIN (PRINCIPAL) PORTAL — CRUD, CLASS SECTION, ALERTS & STATS TABLE
// ---------------------------------------------------------------------------

class AdminPortalScreen extends StatefulWidget {
  const AdminPortalScreen({super.key});

  @override
  State<AdminPortalScreen> createState() => _AdminPortalScreenState();
}

class _AdminPortalScreenState extends State<AdminPortalScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController(text: _generatePassword());
  final _classCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _classCtrl.dispose();
    super.dispose();
  }

  void _registerTeacher() {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text.trim();
    final classSection = _classCtrl.text.trim().toUpperCase();

    if (name.isEmpty || email.isEmpty || pass.isEmpty || classSection.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill in Name, Email, Class Section, and Passkey.'),
        ),
      );
      return;
    }

    MokitStore.instance.addTeacher(
      name: name,
      email: email,
      password: pass,
      classSection: classSection,
    );

    _nameCtrl.clear();
    _emailCtrl.clear();
    _classCtrl.clear();
    _passCtrl.text = _generatePassword();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added $name ($classSection).')),
    );
  }

  void _copyCredentials(TeacherAccount t) {
    final text =
        'MOKİT Classroom Login\nName: ${t.name}\nClass: ${t.classSection}\nEmail: ${t.email}\nPasskey: ${t.password}';
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied credentials for ${t.name}.')),
    );
  }

  Future<void> _showEditDialog(TeacherAccount t) async {
    final nameEdit = TextEditingController(text: t.name);
    final emailEdit = TextEditingController(text: t.email);
    final classEdit = TextEditingController(text: t.classSection);
    final passEdit = TextEditingController(text: t.password);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Teacher Account'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameEdit,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailEdit,
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: classEdit,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Class Section (e.g. 3-A, 4-A)',
                  prefixIcon: Icon(Icons.meeting_room_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: passEdit,
                decoration: InputDecoration(
                  labelText: 'Passkey / Password',
                  prefixIcon: const Icon(Icons.key_outlined),
                  suffixIcon: IconButton(
                    tooltip: 'Generate new passkey',
                    icon: const Icon(Icons.refresh),
                    onPressed: () => passEdit.text = _generatePassword(),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kTeal),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      if (nameEdit.text.trim().isEmpty ||
          emailEdit.text.trim().isEmpty ||
          classEdit.text.trim().isEmpty ||
          passEdit.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All fields are required.')),
        );
        return;
      }
      MokitStore.instance.updateTeacher(
        id: t.id,
        name: nameEdit.text,
        email: emailEdit.text,
        password: passEdit.text,
        classSection: classEdit.text,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Updated ${nameEdit.text.trim()} (Class ${classEdit.text.trim().toUpperCase()}).',
          ),
        ),
      );
    }

    nameEdit.dispose();
    emailEdit.dispose();
    classEdit.dispose();
    passEdit.dispose();
  }

  Future<void> _confirmDelete(TeacherAccount t) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Teacher Account?'),
        content: Text(
          'Are you sure you want to remove ${t.name} (Class ${t.classSection}) from MOKİT?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kDanger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      MokitStore.instance.deleteTeacher(t.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted ${t.name}.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: MokitStore.instance,
      builder: (context, _) {
        final store = MokitStore.instance;
        final unresolvedAlerts =
            store.principalAlerts.where((a) => !a.resolved).toList();

        return Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.white,
            title: const Text(
              'Admin Portal (Principal)',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            actions: [
              IconButton(
                tooltip: 'Sign out',
                icon: const Icon(Icons.logout),
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ---- Urgent Principal Alerts Section ----
              if (store.principalAlerts.isNotEmpty) ...[
                _buildAlertsCard(store, unresolvedAlerts.length),
                const SizedBox(height: 16),
              ],

              // ---- Register New Teacher Card ----
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Register Lecturer & Assign Class',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(
                          labelText: 'Lecturer Full Name',
                          prefixIcon: const Icon(Icons.person_outline),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: 'Email Address',
                                prefixIcon: const Icon(Icons.email_outlined),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _classCtrl,
                              textCapitalization: TextCapitalization.characters,
                              decoration: InputDecoration(
                                labelText: 'Class (e.g. 4-A)',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _passCtrl,
                              decoration: InputDecoration(
                                labelText: 'Assigned Passkey',
                                prefixIcon: const Icon(Icons.key_outlined),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () {
                              setState(() {
                                _passCtrl.text = _generatePassword();
                              });
                            },
                            child: const Text('Generate'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: kTeal),
                          icon: const Icon(Icons.person_add_alt_1),
                          label: const Text('Add Lecturer & Distribute Access'),
                          onPressed: _registerTeacher,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ---- Spike Statistics Table ----
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.bar_chart_rounded, color: kTeal),
                          SizedBox(width: 8),
                          Text(
                            'Teacher Spike Statistics',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          headingRowColor: WidgetStateProperty.all(
                            kTeal.withValues(alpha: 0.08),
                          ),
                          columns: const [
                            DataColumn(label: Text('Teacher')),
                            DataColumn(label: Text('Class')),
                            DataColumn(
                              label: Text('Spikes\nHandled'),
                              numeric: true,
                            ),
                            DataColumn(
                              label: Text('Principal\nAlerts'),
                              numeric: true,
                            ),
                          ],
                          rows: [
                            ...store.teachers.map(
                              (t) => DataRow(
                                cells: [
                                  DataCell(Text(t.name)),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: kSkyBlue.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        t.classSection,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: kSkyBlue,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(Text('${t.spikesHandled}')),
                                  DataCell(Text('${t.escalationsSent}')),
                                ],
                              ),
                            ),
                            DataRow(
                              color: WidgetStateProperty.all(
                                Colors.grey.shade100,
                              ),
                              cells: [
                                const DataCell(
                                  Text(
                                    'Total',
                                    style: TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    '${store.teachers.length} classes',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    '${store.totalSpikesHandled}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    '${store.totalEscalations}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ---- Authorized Lecturers List (Copy / Edit / Delete) ----
              Text(
                'Authorized Lecturers (${store.teachers.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ...store.teachers.map(
                (t) => Card(
                  color: Colors.white,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: kTeal.withValues(alpha: 0.14),
                      child: Text(
                        t.classSection,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: kTeal,
                        ),
                      ),
                    ),
                    title: Text(
                      t.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${t.email}\nPasskey: ${t.password} • Spikes: ${t.spikesHandled}',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Copy credentials',
                          icon: const Icon(Icons.copy_rounded, color: kSkyBlue),
                          onPressed: () => _copyCredentials(t),
                        ),
                        IconButton(
                          tooltip: 'Edit account / class',
                          icon: const Icon(Icons.edit_outlined, color: kTeal),
                          onPressed: () => _showEditDialog(t),
                        ),
                        IconButton(
                          tooltip: 'Delete account',
                          icon: const Icon(Icons.delete_outline, color: kDanger),
                          onPressed: () => _confirmDelete(t),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAlertsCard(MokitStore store, int unresolvedCount) {
    return Card(
      color: unresolvedCount > 0 ? const Color(0xFFFFEBEE) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: unresolvedCount > 0 ? kDanger : Colors.grey.shade300,
          width: unresolvedCount > 0 ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: unresolvedCount > 0 ? kDanger : Colors.grey,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    unresolvedCount > 0
                        ? 'Urgent Assistance Requests ($unresolvedCount)'
                        : 'Past Assistance Requests',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: unresolvedCount > 0 ? kDanger : Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...store.principalAlerts.take(5).map(
              (a) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Class ${a.classSection} • ${a.teacherName} (${_formatTime(a.timestamp)})',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            a.message,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => store.toggleAlertResolved(a.id),
                      child: Text(a.resolved ? 'Resolved' : 'Mark Done'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 6. TEACHER DASHBOARD & ONGOING SESSION (WITH PRINCIPAL ESCALATION BUTTON)
// ---------------------------------------------------------------------------

class TeacherDashboardScreen extends StatefulWidget {
  final String teacherId;
  const TeacherDashboardScreen({super.key, required this.teacherId});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  BluetoothConnection? _btConnection;
  bool _btConnected = false;
  bool _btConnecting = false;
  String _btBuffer = '';

  bool _sessionActive = false;
  int _selectedMinutes = 40;
  int _remainingSeconds = 0;
  Timer? _sessionTimer;

  double _thresholdDba = 70;
  int _sessionSpikes = 0;
  int? _lastPeakDba;
  DateTime? _lastSpikeTime;

  TeacherAccount? get _teacher {
    final store = MokitStore.instance;
    final i = store.teachers.indexWhere((t) => t.id == widget.teacherId);
    return i == -1 ? null : store.teachers[i];
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _btConnection?.dispose();
    super.dispose();
  }

  Future<void> _connectBluetooth() async {
    if (_btConnecting) return;
    setState(() => _btConnecting = true);
    try {
      final bonded = await FlutterBluetoothSerial.instance.getBondedDevices();
      final sensor = bonded.firstWhere(
        (d) => (d.name ?? '').contains('MOKIT_Sensor'),
        orElse: () => throw Exception('MOKIT_Sensor not paired in Android settings'),
      );
      final conn = await BluetoothConnection.toAddress(sensor.address);
      _btConnection = conn;
      setState(() => _btConnected = true);
      _sendThreshold(_thresholdDba.round());

      conn.input?.listen(
        (Uint8List data) {
          _btBuffer += utf8.decode(data, allowMalformed: true);
          while (_btBuffer.contains('\n')) {
            final idx = _btBuffer.indexOf('\n');
            final line = _btBuffer.substring(0, idx).trim();
            _btBuffer = _btBuffer.substring(idx + 1);
            _handleIncomingPacket(line);
          }
        },
        onDone: () {
          if (mounted) setState(() => _btConnected = false);
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bluetooth: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _btConnecting = false);
    }
  }

  void _sendThreshold(int dba) {
    if (_btConnected && _btConnection != null) {
      _btConnection!.output.add(utf8.encode('TH:$dba\n'));
    }
  }

  void _handleIncomingPacket(String line) {
    if (!_sessionActive || line.isEmpty) return;
    final digits = RegExp(r'\d+').firstMatch(line)?.group(0);
    final dba = int.tryParse(digits ?? '') ?? 74;
    if (dba >= _thresholdDba.round()) {
      _onSpikeDetected(dba);
    }
  }

  void _onSpikeDetected(int dba) {
    final teacher = _teacher;
    if (teacher != null) {
      MokitStore.instance.recordSpike(teacher.id);
    }
    setState(() {
      _sessionSpikes += 1;
      _lastPeakDba = dba;
      _lastSpikeTime = DateTime.now();
    });
    triggerTeacherSilentSpikeNotification(dba);
  }

  void _startSession() {
    setState(() {
      _sessionActive = true;
      _sessionSpikes = 0;
      _lastPeakDba = null;
      _lastSpikeTime = null;
      _remainingSeconds = _selectedMinutes * 60;
    });
    _sessionTimer?.cancel();
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds <= 1) {
        timer.cancel();
        if (mounted) setState(() => _sessionActive = false);
      } else if (mounted) {
        setState(() => _remainingSeconds -= 1);
      }
    });
  }

  void _endSession() {
    _sessionTimer?.cancel();
    setState(() => _sessionActive = false);
  }

  Future<void> _editOwnClassSection() async {
    final teacher = _teacher;
    if (teacher == null) return;
    final ctrl = TextEditingController(text: teacher.classSection);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update Current Class Section'),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Class Section (e.g. 3-A, 4-A)',
            prefixIcon: Icon(Icons.meeting_room_outlined),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kTeal),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Update'),
          ),
        ],
      ),
    );
    if (saved == true && ctrl.text.trim().isNotEmpty && mounted) {
      MokitStore.instance.updateClassSection(teacher.id, ctrl.text);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Class updated to ${ctrl.text.trim().toUpperCase()}.'),
        ),
      );
    }
    ctrl.dispose();
  }

  Future<void> _alertPrincipalNow() async {
    final teacher = _teacher;
    if (teacher == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Alert School Principal?'),
        content: Text(
          'This will immediately send the following notification for Class ${teacher.classSection}:\n\n'
          '"There is a sound spike for sensitive children, immediately take the children out of the ${teacher.classSection} class"',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kDanger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send Urgent Alert'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final alert = MokitStore.instance.sendPrincipalAlert(
        teacher: teacher,
        peakDba: _lastPeakDba ?? _thresholdDba.round(),
      );
      await triggerPrincipalEscalationNotification(
        teacher.classSection,
        alert.message,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: kDanger,
            content: Text(
              'Principal notified for Class ${teacher.classSection}.',
            ),
          ),
        );
      }
    }
  }

  String _formatCountdown(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: MokitStore.instance,
      builder: (context, _) {
        final teacher = _teacher;
        if (teacher == null) {
          return const LoginScreen();
        }

        return Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.white,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MOKİT Classroom',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                Text(
                  '${teacher.name} • Class ${teacher.classSection}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Change class section',
                icon: const Icon(Icons.edit_location_alt_outlined, color: kTeal),
                onPressed: _editOwnClassSection,
              ),
              IconButton(
                tooltip: 'Sign out',
                icon: const Icon(Icons.logout),
                onPressed: () {
                  _sessionTimer?.cancel();
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Bluetooth Status Pill
              Center(
                child: ActionChip(
                  avatar: Icon(
                    Icons.bluetooth,
                    color: _btConnected ? kTeal : Colors.black54,
                  ),
                  backgroundColor: _btConnected
                      ? kTeal.withValues(alpha: 0.14)
                      : Colors.grey.shade200,
                  label: Text(
                    _btConnected
                        ? 'Connected: MOKIT_Sensor'
                        : (_btConnecting
                            ? 'Connecting...'
                            : 'Tap to Connect MOKIT_Sensor'),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _btConnected ? kTeal : Colors.black87,
                    ),
                  ),
                  onPressed: _connectBluetooth,
                ),
              ),
              const SizedBox(height: 16),

              // Main Status / Countdown Banner
              Container(
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [kTeal, kSkyBlue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    Icon(
                      _sessionActive
                          ? Icons.vibration_rounded
                          : Icons.notifications_paused_outlined,
                      color: Colors.white,
                      size: 38,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _sessionActive
                          ? 'Silent Alerts Active (Class ${teacher.classSection})'
                          : 'Notifications Paused',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_sessionActive) ...[
                      const SizedBox(height: 8),
                      Text(
                        _formatCountdown(_remainingSeconds),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 44,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'remaining of $_selectedMinutes min session',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Sensitivity Slider Card
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Alert Sensitivity',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Chip(
                            label: Text(
                              '> ${_thresholdDba.round()} dBA',
                              style: const TextStyle(
                                color: kSkyBlue,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            backgroundColor: kSkyBlue.withValues(alpha: 0.12),
                            side: BorderSide.none,
                          ),
                        ],
                      ),
                      Slider(
                        min: 60,
                        max: 85,
                        divisions: 5,
                        value: _thresholdDba,
                        activeColor: kTeal,
                        onChanged: (v) {
                          setState(() => _thresholdDba = v);
                          _sendThreshold(v.round());
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _lastPeakDba != null && _lastSpikeTime != null
                                ? 'Peak spike ($_lastPeakDba dBA) at ${_formatTime(_lastSpikeTime!)}'
                                : 'No spikes yet in this session',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.black54,
                            ),
                          ),
                          Text(
                            'Spikes: $_sessionSpikes',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: kTeal,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (!_sessionActive) ...[
                // Duration selector
                const Text(
                  'Select Lesson Duration',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  children: [30, 40, 50]
                      .map(
                        (m) => ChoiceChip(
                          label: Text('$m min'),
                          selected: _selectedMinutes == m,
                          onSelected: (_) => setState(() => _selectedMinutes = m),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: kTeal),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Start Session'),
                    onPressed: _startSession,
                  ),
                ),
              ] else ...[
                // Test silent vibration button
                TextButton.icon(
                  icon: const Icon(Icons.vibration, color: kSkyBlue),
                  label: const Text('Test Silent Vibration & Notification (74 dBA)'),
                  onPressed: () => _onSpikeDetected(74),
                ),
                const SizedBox(height: 10),

                // ---- URGENT: ALERT PRINCIPAL BUTTON ----
                SizedBox(
                  height: 54,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: kDanger,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.sos_rounded),
                    label: Text(
                      'Alert Principal — Need Help (Class ${teacher.classSection})',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: _alertPrincipalNow,
                  ),
                ),
                const SizedBox(height: 12),

                // End Session Button
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black87,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _endSession,
                    child: const Text('End Session'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
