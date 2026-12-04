import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vibration/vibration.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Bildirim sistemini başlat
  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');
  const InitializationSettings initializationSettings =
      InitializationSettings(android: initializationSettingsAndroid);
  await flutterLocalNotificationsPlugin.initialize(initializationSettings);

  // Android 13+ bildirim izni iste
  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.requestNotificationsPermission();

  runApp(const MokitApp());
}

class AppUser {
  final String name;
  final String email;
  final String password;
  final String role;

  AppUser({
    required this.name,
    required this.email,
    required this.password,
    required this.role,
  });
}

class AuthRepository {
  static final List<AppUser> users = [
    AppUser(
      name: 'School Administrator',
      email: 'admin@gmail.com',
      password: 'admin123',
      role: 'admin',
    ),
    AppUser(
      name: 'Ayşe Yılmaz',
      email: 'teacher@gmail.com',
      password: '123456',
      role: 'teacher',
    ),
  ];

  static AppUser? authenticate(String email, String password) {
    try {
      return users.firstWhere(
        (u) =>
            u.email.toLowerCase() == email.trim().toLowerCase() &&
            u.password == password.trim(),
      );
    } catch (_) {
      return null;
    }
  }
}

class MokitApp extends StatelessWidget {
  const MokitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MOKİT Classroom Monitor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F9F9),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00897B),
          primary: const Color(0xFF00897B),
          secondary: const Color(0xFF0288D1),
          surface: Colors.white,
        ),
      ),
      home: const LoginScreen(),
    );
  }
}

// ============================================================================
// 1. LOGIN & AUTHENTICATION SCREEN
// ============================================================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  String? _errorMessage;

  void _handleLogin() {
    final user = AuthRepository.authenticate(
      _emailController.text,
      _passwordController.text,
    );

    if (user == null) {
      setState(() {
        _errorMessage = "Invalid Gmail address or password.";
      });
      return;
    }

    setState(() => _errorMessage = null);

    if (user.role == 'admin') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => AdminDashboardScreen(admin: user)),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ClassroomMonitorScreen(teacher: user),
        ),
      );
    }
  }

  void _fillDemoCredentials(String email, String pass) {
    setState(() {
      _emailController.text = email;
      _passwordController.text = pass;
      _errorMessage = null;
    });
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: const BoxDecoration(
                      color: Color(0xFFE0F2F1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.graphic_eq_rounded,
                      size: 44,
                      color: Color(0xFF00897B),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "MOKİT Classroom",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A3A3A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Sensory-Safe Classroom Acoustic Monitor",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00897B).withOpacity(0.08),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: "Gmail Address",
                            hintText: "name@gmail.com",
                            prefixIcon: const Icon(Icons.email_outlined,
                                color: Color(0xFF00897B)),
                            filled: true,
                            fillColor: const Color(0xFFF4F9F9),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: "Password",
                            prefixIcon: const Icon(Icons.lock_outline,
                                color: Color(0xFF00897B)),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: Colors.grey,
                              ),
                              onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword),
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF4F9F9),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        ElevatedButton(
                          onPressed: _handleLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF00897B),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: const Text(
                            "Sign In",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    "Quick Demo Login:",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ActionChip(
                        label: const Text("Admin Login"),
                        backgroundColor: const Color(0xFFE1F5FE),
                        labelStyle: const TextStyle(
                          color: Color(0xFF0288D1),
                          fontWeight: FontWeight.w600,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        onPressed: () =>
                            _fillDemoCredentials('admin@gmail.com', 'admin123'),
                      ),
                      const SizedBox(width: 10),
                      ActionChip(
                        label: const Text("Teacher Login"),
                        backgroundColor: const Color(0xFFE0F2F1),
                        labelStyle: const TextStyle(
                          color: Color(0xFF00695C),
                          fontWeight: FontWeight.w600,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        onPressed: () =>
                            _fillDemoCredentials('teacher@gmail.com', '123456'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 2. ADMIN DASHBOARD
// ============================================================================
class AdminDashboardScreen extends StatefulWidget {
  final AppUser admin;
  const AdminDashboardScreen({super.key, required this.admin});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  void _generateRandomPassword() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random();
    final pass =
        List.generate(6, (_) => chars[rnd.nextInt(chars.length)]).join();
    setState(() {
      _passwordController.text = pass;
    });
  }

  void _registerLecturer() {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text.trim();

    if (name.isEmpty || !email.endsWith('@gmail.com') || password.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
              "Please enter a name, a valid @gmail.com address, and a password (min 4 chars)."),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
      return;
    }

    final exists =
        AuthRepository.users.any((u) => u.email.toLowerCase() == email);
    if (exists) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("This Gmail account is already registered."),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
      return;
    }

    setState(() {
      AuthRepository.users.add(
        AppUser(name: name, email: email, password: password, role: 'teacher'),
      );
      _nameController.clear();
      _emailController.clear();
      _passwordController.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Account created & password assigned for $email"),
        backgroundColor: const Color(0xFF00897B),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  void _copyCredentials(AppUser user) {
    final text =
        "MOKİT Classroom Login\nEmail: ${user.email}\nPassword: ${user.password}";
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Copied credentials for ${user.name} to clipboard!"),
        backgroundColor: const Color(0xFF0288D1),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final teachers =
        AuthRepository.users.where((u) => u.role == 'teacher').toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "Admin Portal",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF1A3A3A),
          ),
        ),
        actions: [
          IconButton(
            tooltip: "Logout",
            icon: const Icon(Icons.logout_rounded, color: Color(0xFF0288D1)),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 15,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      "Register Lecturer & Assign Password",
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A3A3A),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: "Lecturer Full Name",
                        prefixIcon: const Icon(Icons.person_outline,
                            color: Color(0xFF00897B)),
                        filled: true,
                        fillColor: const Color(0xFFF4F9F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: "Lecturer Gmail (...@gmail.com)",
                        prefixIcon: const Icon(Icons.email_outlined,
                            color: Color(0xFF00897B)),
                        filled: true,
                        fillColor: const Color(0xFFF4F9F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _passwordController,
                            decoration: InputDecoration(
                              labelText: "Assigned Password",
                              prefixIcon: const Icon(Icons.vpn_key_outlined,
                                  color: Color(0xFF0288D1)),
                              filled: true,
                              fillColor: const Color(0xFFF4F9F9),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: _generateRandomPassword,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFE1F5FE),
                            foregroundColor: const Color(0xFF0288D1),
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text("Generate",
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: _registerLecturer,
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: const Text(
                        "Add Lecturer & Distribute Access",
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00897B),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                "Authorized Lecturers (${teachers.length})",
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A3A3A),
                ),
              ),
              const SizedBox(height: 12),
              ...teachers.map(
                (t) => Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: const Color(0xFFE0F2F1),
                        foregroundColor: const Color(0xFF00695C),
                        child: Text(t.name[0].toUpperCase()),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Color(0xFF1A3A3A),
                              ),
                            ),
                            Text(
                              t.email,
                              style: TextStyle(
                                  fontSize: 13, color: Colors.grey.shade600),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE1F5FE),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                "Password: ${t.password}",
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF0288D1),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: "Copy Credentials to Send",
                        icon: const Icon(Icons.copy_rounded,
                            color: Color(0xFF00897B)),
                        onPressed: () => _copyCredentials(t),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 3. LECTURER / TEACHER MONITOR UI (ESP32 BLUETOOTH + VIBRATION + NOTIFICATION)
// ============================================================================
class ClassroomMonitorScreen extends StatefulWidget {
  final AppUser teacher;
  const ClassroomMonitorScreen({super.key, required this.teacher});

  @override
  State<ClassroomMonitorScreen> createState() => _ClassroomMonitorScreenState();
}

class _ClassroomMonitorScreenState extends State<ClassroomMonitorScreen> {
  // Oturum Durumu
  bool _isSessionActive = false;
  int _selectedDurationMinutes = 40;
  int _remainingSeconds = 0;
  Timer? _sessionTimer;

  // ESP32 Bluetooth Serial Durumu
  BluetoothConnection? _btConnection;
  bool _isConnecting = false;
  bool _isHardwareConnected = false;
  String _connectedDeviceName = "MOKIT_Sensor";
  String _serialBuffer = "";

  // Eşik ve Log Durumu
  double _noiseThresholdDb = 70.0;
  int _spikeCount = 0;
  String _lastAlertTime = "No spikes recorded";

  @override
  void initState() {
    super.initState();
    _autoConnectToEsp32();
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _btConnection?.dispose();
    super.dispose();
  }

  Future<void> _autoConnectToEsp32() async {
    if (_isConnecting) return;
    setState(() => _isConnecting = true);

    try {
      List<BluetoothDevice> bondedDevices =
          await FlutterBluetoothSerial.instance.getBondedDevices();

      BluetoothDevice? targetDevice;
      for (var d in bondedDevices) {
        final name = (d.name ?? "").toUpperCase();
        if (name.contains("MOKIT") || name.contains("ESP32")) {
          targetDevice = d;
          break;
        }
      }

      if (targetDevice != null) {
        final connection =
            await BluetoothConnection.toAddress(targetDevice.address);
        setState(() {
          _btConnection = connection;
          _isHardwareConnected = true;
          _connectedDeviceName = targetDevice!.name ?? "MOKIT_Sensor";
        });

        _sendThresholdToEsp32(_noiseThresholdDb.toInt());

        connection.input?.listen((Uint8List data) {
          _serialBuffer += utf8.decode(data, allowMalformed: true);
          while (_serialBuffer.contains('\n')) {
            final lineEnd = _serialBuffer.indexOf('\n');
            final packet = _serialBuffer.substring(0, lineEnd).trim();
            _serialBuffer = _serialBuffer.substring(lineEnd + 1);
            if (packet.isNotEmpty) {
              _handleIncomingPacket(packet);
            }
          }
        }).onDone(() {
          if (mounted) {
            setState(() {
              _isHardwareConnected = false;
              _btConnection = null;
            });
          }
        });
      }
    } catch (_) {
      // Çevrimdışı/demo modunda çalışmaya devam eder
    } finally {
      if (mounted) {
        setState(() => _isConnecting = false);
      }
    }
  }

  // ESP32'den gelen her türlü eşik aşımı paketini yakalar ("SPIKE:74", "74", "ALERT" vb.)
  void _handleIncomingPacket(String packet) {
    final upper = packet.toUpperCase();
    double? dbVal;

    if (upper.startsWith("SPIKE:")) {
      dbVal = double.tryParse(upper.substring(6).trim());
    } else if (upper.contains("ALERT") || upper.contains("HIGH") || upper.contains("SES")) {
      dbVal = _noiseThresholdDb;
    } else {
      // Doğrudan sayı geldiyse (ör: "75" veya "74.5")
      final numeric = double.tryParse(upper.replaceAll(RegExp(r'[^0-9.]'), ''));
      if (numeric != null && numeric >= _noiseThresholdDb) {
        dbVal = numeric;
      }
    }

    if (dbVal != null) {
      _onNoiseSpikeDetected(dbVal);
    }
  }

  void _sendThresholdToEsp32(int thresholdDb) {
    if (_btConnection != null && _btConnection!.isConnected) {
      _btConnection!.output.add(ascii.encode("TH:$thresholdDb\n"));
    }
  }

  void _startSession(int minutes) {
    _sessionTimer?.cancel();
    setState(() {
      _selectedDurationMinutes = minutes;
      _remainingSeconds = minutes * 60;
      _isSessionActive = true;
      _spikeCount = 0;
      _lastAlertTime = "Monitoring active...";
    });

    _sendThresholdToEsp32(_noiseThresholdDb.toInt());

    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        setState(() {
          _remainingSeconds--;
        });
      } else {
        _stopSession(completedNaturally: true);
      }
    });
  }

  void _stopSession({bool completedNaturally = false}) {
    _sessionTimer?.cancel();
    setState(() {
      _isSessionActive = false;
      _remainingSeconds = 0;
    });

    if (completedNaturally && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Class session ended. Notifications paused.'),
          backgroundColor: const Color(0xFF0288D1),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
    }
  }

  // Ses sınırı aşıldığında TELEFONU TİTRETİR ve SESSİZ BİLDİRİM GÖNDERİR
  Future<void> _onNoiseSpikeDetected(double measuredDb) async {
    if (!_isSessionActive) return;

    // 1. Güçlü donanım titreşimi (Çift darbe: 350ms titre, 150ms dur, 350ms titre)
    final hasVibrator = await Vibration.hasVibrator() ?? false;
    if (hasVibrator) {
      Vibration.vibrate(pattern: [0, 350, 150, 350]);
    } else {
      await HapticFeedback.heavyImpact();
    }

    // 2. Üst bildirim çubuğuna SESSİZ sistem bildirimi düşür
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'mokit_silent_alerts',
      'MOKİT Sessiz Gürültü Uyarıları',
      channelDescription: 'Sınıf gürültü eşiği aşıldığında öğretmeni titreşimle uyarır',
      importance: Importance.high,
      priority: Priority.high,
      playSound: false, // Sınıftaki öğrencileri rahatsız etmemek için SESSİZ
      enableVibration: true,
    );

    const NotificationDetails notificationDetails =
        NotificationDetails(android: androidDetails);

    await flutterLocalNotificationsPlugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      'MOKİT Ses Eşiği Aşıldı (${measuredDb.toStringAsFixed(0)} dBA)',
      'Sınıf gürültü seviyesi belirlenen sınırın üzerine çıktı.',
      notificationDetails,
    );

    final now = TimeOfDay.now();
    final formattedTime =
        "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}";

    if (mounted) {
      setState(() {
        _spikeCount++;
        _lastAlertTime =
            "Peak spike (${measuredDb.toStringAsFixed(0)} dBA) at $formattedTime";
      });
    }
  }

  void _showDurationSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const Text(
                "Select Lesson Duration",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A3A3A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Silent vibration alerts stay active during this session.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(child: _buildPresetButton(30)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildPresetButton(40)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildPresetButton(50)),
                ],
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _showCustomTimeDialog();
                },
                icon: const Icon(Icons.dialpad_rounded, size: 20),
                label: const Text(
                  "Enter custom time interval",
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0288D1),
                  side: const BorderSide(color: Color(0xFF0288D1), width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPresetButton(int minutes) {
    return ElevatedButton(
      onPressed: () {
        Navigator.pop(context);
        _startSession(minutes);
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFE0F2F1),
        foregroundColor: const Color(0xFF00695C),
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      child: Column(
        children: [
          Text(
            "$minutes",
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const Text(
            "minutes",
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  void _showCustomTimeDialog() {
    String customInput = "";

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void appendDigit(String digit) {
              if (customInput.length < 3) {
                setDialogState(() {
                  customInput += digit;
                });
              }
            }

            void backspace() {
              if (customInput.isNotEmpty) {
                setDialogState(() {
                  customInput =
                      customInput.substring(0, customInput.length - 1);
                });
              }
            }

            Widget buildKey(String label, {VoidCallback? onTap}) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: onTap ?? () => appendDigit(label),
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F9F9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: label == 'DEL'
                          ? const Icon(Icons.backspace_outlined,
                              size: 20, color: Color(0xFF0288D1))
                          : Text(
                              label,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1A3A3A),
                              ),
                            ),
                    ),
                  ),
                ),
              );
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
              ),
              title: const Text(
                "Custom Time Interval",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A3A3A),
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2F1),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      customInput.isEmpty ? "0 min" : "$customInput min",
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF00695C),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    buildKey("1"),
                    buildKey("2"),
                    buildKey("3"),
                  ]),
                  Row(children: [
                    buildKey("4"),
                    buildKey("5"),
                    buildKey("6"),
                  ]),
                  Row(children: [
                    buildKey("7"),
                    buildKey("8"),
                    buildKey("9"),
                  ]),
                  Row(children: [
                    const Expanded(child: SizedBox()),
                    buildKey("0"),
                    buildKey("DEL", onTap: backspace),
                  ]),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel",
                      style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  onPressed: () {
                    final val = int.tryParse(customInput);
                    if (val != null && val > 0) {
                      Navigator.pop(context);
                      _startSession(val);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00897B),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text("Start Session"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _formatRemainingTime(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "MOKİT Classroom",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Color(0xFF1A3A3A),
              ),
            ),
            Text(
              "Welcome, ${widget.teacher.name}",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: "Logout",
            icon: const Icon(Icons.logout_rounded, color: Color(0xFF0288D1)),
            onPressed: () {
              _sessionTimer?.cancel();
              _btConnection?.dispose();
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(30),
                  onTap: _isHardwareConnected ? null : _autoConnectToEsp32,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: _isHardwareConnected
                          ? const Color(0xFFE0F2F1)
                          : const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isHardwareConnected
                              ? Icons.bluetooth_connected_rounded
                              : Icons.bluetooth_searching_rounded,
                          size: 16,
                          color: _isHardwareConnected
                              ? const Color(0xFF00897B)
                              : Colors.orange.shade800,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _isHardwareConnected
                              ? "Connected: $_connectedDeviceName"
                              : (_isConnecting
                                  ? "Connecting to ESP32..."
                                  : "ESP32 Not Paired (Tap to Retry)"),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _isHardwareConnected
                                ? const Color(0xFF00695C)
                                : Colors.orange.shade800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _isSessionActive
                        ? [const Color(0xFF00897B), const Color(0xFF0288D1)]
                        : [Colors.white, const Color(0xFFEBF5F5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00897B).withOpacity(0.12),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Icon(
                      _isSessionActive
                          ? Icons.vibration_rounded
                          : Icons.notifications_paused_rounded,
                      size: 44,
                      color: _isSessionActive
                          ? Colors.white
                          : const Color(0xFF0288D1),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isSessionActive
                          ? "Silent Alerts Active"
                          : "Notifications Paused",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _isSessionActive
                            ? Colors.white
                            : const Color(0xFF1A3A3A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_isSessionActive) ...[
                      Text(
                        _formatRemainingTime(_remainingSeconds),
                        style: const TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 1.5,
                        ),
                      ),
                      Text(
                        "remaining of $_selectedDurationMinutes min session",
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                    ] else ...[
                      Text(
                        "Tap Start Session when class begins to receive discreet noise spike vibrations.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Alert Sensitivity",
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A3A3A),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE1F5FE),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            "> ${_noiseThresholdDb.toInt()} dBA",
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0288D1),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _noiseThresholdDb,
                      min: 60,
                      max: 85,
                      divisions: 5,
                      activeColor: const Color(0xFF00897B),
                      inactiveColor: const Color(0xFFE0F2F1),
                      onChanged: (val) {
                        setState(() {
                          _noiseThresholdDb = val;
                        });
                        _sendThresholdToEsp32(val.toInt());
                      },
                    ),
                    const Divider(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _lastAlertTime,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                        Text(
                          "Spikes: $_spikeCount",
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF00897B),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (_isSessionActive)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextButton.icon(
                    onPressed: () => _onNoiseSpikeDetected(74.0),
                    icon: const Icon(Icons.vibration, size: 18),
                    label: const Text("Test Titreşim & Bildirim (74 dBA)"),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF0288D1),
                    ),
                  ),
                ),
              ElevatedButton(
                onPressed: _isSessionActive
                    ? () => _stopSession()
                    : _showDurationSelector,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isSessionActive
                      ? const Color(0xFFE57373)
                      : const Color(0xFF00897B),
                  foregroundColor: Colors.white,
                  elevation: 2,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
                child: Text(
                  _isSessionActive ? "End Session" : "Start Session",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}