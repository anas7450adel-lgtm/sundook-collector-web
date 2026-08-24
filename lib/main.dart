import 'dartd:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

void main() {
  runApp(const SundookCollectorApp());
}

class SundookCollectorApp extends StatelessWidget {
  const SundookCollectorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'محطة الأنوار - تطبيق المحصل',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.teal,
        useMaterial3: true,
      ),
      home: const AuthCheckScreen(),
    );
  }
}

// 1. شاشة التحقق من تسجل الدخول والمزامنة
class AuthCheckScreen extends StatefulWidget {
  const AuthCheckScreen({super.key});

  @override
  State<AuthCheckScreen> createState() => _AuthCheckScreenState();
}

class _AuthCheckScreenState extends State<AuthCheckScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuthAndSync();
  }

  Future<void> _checkAuthAndSync() async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString('user_email');

    // مزامنة أوفلاين تلقائية عند فتح التطبيق
    _syncOfflineData();

    if (email != null && email.isNotEmpty) {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => HomeScreen(userEmail: email)),
        );
      }
    } else {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const RegisterScreen()),
        );
      }
    }
  }

  // دالة مزامنة التوريدات المحفوظة أثناء عدم وجود إنترنت
  Future<void> _syncOfflineData() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult != ConnectivityResult.none) {
      final prefs = await SharedPreferences.getInstance();
      List<String> offlineList = prefs.getStringList('offline_receipts') ?? [];

      if (offlineList.isNotEmpty) {
        List<String> remainingList = [];
        for (String item in offlineList) {
          try {
            var data = jsonDecode(item);
            final response = await http.post(
              Uri.parse('https://sundook-api-1.onrender.com/api/receipts'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(data),
            );
            if (response.statusCode != 200) {
              remainingList.add(item);
            }
          } catch (_) {
            remainingList.add(item);
          }
        }
        await prefs.setStringList('offline_receipts', remainingList);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}

// 2. شاشة تسجيل محصل جديد
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isLoading = false;

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final response = await http.post(
        Uri.parse('https://sundook-api-1.onrender.com/api/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': _nameController.text.trim(),
          'email': _emailController.text.trim(),
          'phone': _phoneController.text.trim(),
          'role': 'collector',
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_email', _emailController.text.trim());
        await prefs.setString('user_name', _nameController.text.trim());

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم التسجيل! بانتظار موافقة الإدارة.'), backgroundColor: Colors.green),
          );
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => HomeScreen(userEmail: _emailController.text.trim())),
          );
        }
      } else {
        throw Exception(data['error'] ?? 'فشل التسجيل');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ: ${e.toString()}'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تسجيل محصل - محطة الأنوار')),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              children: [
                const Icon(Icons.flash_on, size: 80, color: Colors.amber),
                const SizedBox(height: 10),
                const Text('نظام توريد اليومية', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'اسم المحصل الرباعي', border: OutlineInputBorder()),
                  validator: (v) => v!.isEmpty ? 'يرجى إدخال الاسم' : null,
                ),
                const SizedBox(height: 15),
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(labelText: 'البريد الإلكتروني', border: OutlineInputBorder()),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => v!.isEmpty ? 'يرجى إدخال البريد' : null,
                ),
                const SizedBox(height: 15),
                TextFormField(
                  controller: _phoneController,
                  decoration: const InputDecoration(labelText: 'رقم الهاتف', border: OutlineInputBorder()),
                  keyboardType: TextInputType.phone,
                  validator: (v) => v!.isEmpty ? 'يرجى إدخال رقم الهاتف' : null,
                ),
                const SizedBox(height: 25),
                _isLoading
                    ? const CircularProgressIndicator()
                    : ElevatedButton(
                        style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: Colors.teal),
                        onPressed: _register,
                        child: const Text('إرسال الطلب', style: TextStyle(color: Colors.white, fontSize: 18)),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// 3. شاشة إدخال وتوريد اليومية بالرقم التسلسلي التلقائي
class HomeScreen extends StatefulWidget {
  final String userEmail;
  const HomeScreen({super.key, required this.userEmail});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cashController = TextEditingController();
  final _bankController = TextEditingController();
  final _expressController = TextEditingController();
  final _notesController = TextEditingController();

  String _userName = '';
  String _serialNo = 'جاري الجلب...';
  bool _isOnline = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _fetchNextSerialNo();
  }

  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _userName = prefs.getString('user_name') ?? 'محصل ميداني';
    });
  }

  // جلب الرقم التسلسلي التالي من القاعدة بصيغة 00001
  Future<void> _fetchNextSerialNo() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult == ConnectivityResult.none) {
      setState(() {
        _isOnline = false;
        _serialNo = 'OFF-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}';
      });
    } else {
      try {
        final res = await http.get(Uri.parse('https://sundook-api-1.onrender.com/api/receipts/next-serial'));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          int nextNum = data['next_number'] ?? 1;
          setState(() {
            _isOnline = true;
            // تنسيق الرقم التسلسلي ليكون خماسي الخانات (مثل: 00001)
            _serialNo = nextNum.toString().padLeft(5, '0');
          });
        }
      } catch (_) {
        setState(() {
          _isOnline = false;
          _serialNo = 'OFF-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}';
        });
      }
    }
  }

  double get _totalAmount {
    double cash = double.tryParse(_cashController.text) ?? 0;
    double bank = double.tryParse(_bankController.text) ?? 0;
    double express = double.tryParse(_expressController.text) ?? 0;
    return cash + bank + express;
  }

  Future<void> _submitReceipt() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    Map<String, dynamic> receiptData = {
      'serial_no': _serialNo,
      'client_email': widget.userEmail,
      'client_name': _userName,
      'cash_amount': double.tryParse(_cashController.text) ?? 0,
      'bank_amount': double.tryParse(_bankController.text) ?? 0,
      'express_amount': double.tryParse(_expressController.text) ?? 0,
      'notes': _notesController.text,
      'date': DateTime.now().toIso8601String().split('T')[0],
      'is_offline': !_isOnline,
    };

    if (!_isOnline) {
      // الحفظ محلياً في حالة الأوفلاين
      final prefs = await SharedPreferences.getInstance();
      List<String> offlineReceipts = prefs.getStringList('offline_receipts') ?? [];
      offlineReceipts.add(jsonEncode(receiptData));
      await prefs.setStringList('offline_receipts', offlineReceipts);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('حُفظ التوريد مؤقتاً (أوفلاين). سيتم منحه رقماً تسلسلياً حقيقياً ومزامنته فور توفر النت.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } else {
      // إرسال مباشر للسيرفر
      try {
        final response = await http.post(
          Uri.parse('https://sundook-api-1.onrender.com/api/receipts'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(receiptData),
        );

        if (response.statusCode == 200) {
          // إرسال إشعار لحظي لتطبيق المستلم / أمين الصندوق
          await http.post(
            Uri.parse('https://sundook-api-1.onrender.com/api/notifications/send'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'client_email': 'anas7450adel@gmail.com',
              'title': 'توريد جديد من المحصل $_userName',
              'message': 'السند رقم: $_serialNo - بمبلغ إجمالي: $_totalAmount ريال',
            }),
          );

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('تم رفع السند رقم ($_serialNo) وتنبيه أمين الصندوق بنجاح!'), backgroundColor: Colors.green),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('خطأ في الرفع: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }

    // إعادة تفريغ الحقول وتحديث الرقم التسلسلي السحابي
    _cashController.clear();
    _bankController.clear();
    _expressController.clear();
    _notesController.clear();
    _fetchNextSerialNo();

    setState(() => _isSubmitting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('المحصل: $_userName'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchNextSerialNo,
            tooltip: 'تحديث الرقم التسلسلي',
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAlignment.start,
            children: [
              Card(
                color: _isOnline ? Colors.teal.shade50 : Colors.amber.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('الرقم التسلسلي: $_serialNo', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(_isOnline ? 'أونلاين (متصل)' : 'أوفلاين (مؤقت)', style: TextStyle(color: _isOnline ? Colors.green : Colors.deepOrange, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 15),
              const Text('تفاصيل المبالغ الموردة (بالريال):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 10),
              TextFormField(
                controller: _cashController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'مبلغ الكاش (مسلّم للصندوق)', border: OutlineInputBorder(), prefixIcon: Icon(Icons.money)),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bankController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'مبلغ توريد الصراف', border: OutlineInputBorder(), prefixIcon: Icon(Icons.account_balance)),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _expressController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'مبلغ حوالة اكسبرس', border: OutlineInputBorder(), prefixIcon: Icon(Icons.phone_android)),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesController,
                decoration: const InputDecoration(labelText: 'ملاحظات / إجمالي مقبوضات السندات', border: OutlineInputBorder(), prefixIcon: Icon(Icons.note)),
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.teal, borderRadius: BorderRadius.circular(8)),
                child: Column(
                  children: [
                    const Text('إجمالي التوريد', style: TextStyle(color: Colors.white70, fontSize: 14)),
                    Text('$_totalAmount ريال', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _isSubmitting
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: Colors.teal,
                      ),
                      onPressed: _submitReceipt,
                      icon: const Icon(Icons.send, color: Colors.white),
                      label: const Text('حفظ وإرسال التوريد لتطبيق المستلم', style: TextStyle(color: Colors.white, fontSize: 18)),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
