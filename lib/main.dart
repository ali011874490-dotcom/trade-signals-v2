import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const List<String> kPriceSources = [
  'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum,gold&vs_currencies=usd&include_24hr_change=true',
  'https://api.coinbase.com/v2/prices/BTC-USD/spot',
];

void main() {
  runApp(const TradeSignalsApp());
}

class TradeSignalsApp extends StatelessWidget {
  const TradeSignalsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'إشارات التداول',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0D1117),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF161B22),
          elevation: 0,
        ),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: SignalsHomePage(),
      ),
    );
  }
}

class SignalItem {
  final String symbol;
  final String name;
  final String action;
  final double price;
  final double entry;
  final double stopLoss;
  final double target1;
  final double change24h;

  SignalItem({
    required this.symbol,
    required this.name,
    required this.action,
    required this.price,
    required this.entry,
    required this.stopLoss,
    required this.target1,
    required this.change24h,
  });
}

class SignalsHomePage extends StatefulWidget {
  const SignalsHomePage({super.key});

  @override
  State<SignalsHomePage> createState() => _SignalsHomePageState();
}

class _SignalsHomePageState extends State<SignalsHomePage> {
  bool _isLoading = false;
  String _status = 'جاهز للتحديث';
  DateTime? _lastUpdated;

  List<SignalItem> _signals = [
    SignalItem(
      symbol: 'BTC/USDT',
      name: 'بيتكوين',
      action: 'شراء (LONG)',
      price: 94250.0,
      entry: 94000.0,
      stopLoss: 92500.0,
      target1: 96800.0,
      change24h: 2.1,
    ),
    SignalItem(
      symbol: 'XAU/USD',
      name: 'الذهب',
      action: 'شراء (LONG)',
      price: 2635.5,
      entry: 2630.0,
      stopLoss: 2612.0,
      target1: 2665.0,
      change24h: 0.65,
    ),
    SignalItem(
      symbol: 'EUR/USD',
      name: 'اليورو / دولار',
      action: 'بيع (SHORT)',
      price: 1.0420,
      entry: 1.0440,
      stopLoss: 1.0490,
      target1: 1.0360,
      change24h: -0.32,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _refreshPrices();
  }

  Future<void> _refreshPrices() async {
    setState(() {
      _isLoading = true;
      _status = 'جاري جلب الأسعار...';
    });

    double? btcPrice;
    double btcChange = 2.1;

    try {
      final uri = Uri.parse(kPriceSources[0]);
      final res = await http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['bitcoin'] is Map) {
          btcPrice = (data['bitcoin']['usd'] as num?)?.toDouble();
          btcChange = (data['bitcoin']['usd_24h_change'] as num?)?.toDouble() ?? btcChange;
        }
      }
    } catch (_) {
      // المحاولة الاحتياطية من Coinbase
      try {
        final uri = Uri.parse(kPriceSources[1]);
        final res = await http.get(uri).timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          if (data is Map && data['data'] is Map) {
            btcPrice = double.tryParse(data['data']['amount'].toString());
          }
        }
      } catch (_) {}
    }

    if (!mounted) return;

    setState(() {
      if (btcPrice != null) {
        _signals[0] = SignalItem(
          symbol: 'BTC/USDT',
          name: 'بيتكوين',
          action: btcChange >= 0 ? 'شراء (LONG)' : 'بيع (SHORT)',
          price: btcPrice,
          entry: btcPrice,
          stopLoss: btcChange >= 0 ? btcPrice * 0.98 : btcPrice * 1.02,
          target1: btcChange >= 0 ? btcPrice * 1.03 : btcPrice * 0.97,
          change24h: btcChange,
        );
        _status = 'تم التحديث من السوق المباشر';
      } else {
        _status = 'وضع البيانات الاحتياطية (تأكد من الاتصال)';
      }
      _lastUpdated = DateTime.now();
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إشارات التداول - V2'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _refreshPrices,
            icon: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: const Color(0xFF161B22),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_status, style: const TextStyle(color: Colors.grey, fontSize: 13)),
                if (_lastUpdated != null)
                  Text(
                    '${_lastUpdated!.hour.toString().padLeft(2, '0')}:${_lastUpdated!.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshPrices,
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _signals.length,
                itemBuilder: (context, index) {
                  final s = _signals[index];
                  final isBuy = s.action.contains('شراء');
                  final color = isBuy ? Colors.greenAccent : Colors.redAccent;
                  return Card(
                    color: const Color(0xFF161B22),
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: color.withOpacity(0.35)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${s.symbol}  •  ${s.name}',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  s.action,
                                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'السعر الحالي: ${s.price.toStringAsFixed(s.symbol.contains('EUR') ? 4 : 2)}',
                            style: const TextStyle(fontSize: 15, color: Colors.white70),
                          ),
                          const Divider(height: 20, color: Colors.white12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('الدخول: ${s.entry.toStringAsFixed(s.symbol.contains('EUR') ? 4 : 2)}'),
                              Text(
                                'وقف الخسارة: ${s.stopLoss.toStringAsFixed(s.symbol.contains('EUR') ? 4 : 2)}',
                                style: const TextStyle(color: Colors.redAccent),
                              ),
                              Text(
                                'الهدف: ${s.target1.toStringAsFixed(s.symbol.contains('EUR') ? 4 : 2)}',
                                style: const TextStyle(color: Colors.greenAccent),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
