import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const List> kPriceSources = [
  {
    'name': 'coinbase',
    'url': 'https://api.coinbase.com/v2/prices/BTC-USD/spot',
  },
  {
    'name': 'coingecko',
    'url':
        'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin&vs_currencies=usd',
  },
  {
    'name': 'kraken',
    'url': 'https://api.kraken.com/0/public/Ticker?pair=XBTUSD',
  },
];

class PriceResult {
  final double? price;
  final String source;
  final String status;

  const PriceResult({
    required this.price,
    required this.source,
    required this.status,
  });
}

class MarketApi {
  final http.Client _client;
  MarketApi({http.Client? client}) : _client = client ?? http.Client();

  Future<PriceResult> fetchBtcPrice() async {
    final errors = <String>[];

    for (final src in kPriceSources) {
      final name = src['name']!;
      final url = src['url']!;
      try {
        final res = await _client
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 8));

        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body);
          final price = _extractPrice(name, decoded);
          if (price != null) {
            return PriceResult(
              price: price,
              source: name,
              status: 'متصل عبر $name',
            );
          }
          errors.add('$name: تنسيق غير متوقع');
        } else {
          errors.add('$name: HTTP ${res.statusCode}');
        }
      } catch (e) {
        final firstLine = e.toString().split('\n').first;
        errors.add('$name: $firstLine');
      }
    }

    return PriceResult(
      price: null,
      source: '-',
      status: 'تعذر الاتصال:\n${errors.join("\n")}',
    );
  }

  double? _extractPrice(String source, dynamic json) {
    if (json is! Map<String, dynamic>) return null;

    if (source == 'coinbase') {
      final data = json['data'];
      if (data is Map<String, dynamic> && data['amount'] != null) {
        return double.tryParse(data['amount'].toString());
      }
    } else if (source == 'coingecko') {
      final btc = json['bitcoin'];
      if (btc is Map<String, dynamic> && btc['usd'] != null) {
        return double.tryParse(btc['usd'].toString());
      }
    } else if (source == 'kraken') {
      final result = json['result'];
      if (result is Map<String, dynamic> && result.isNotEmpty) {
        final first = result.values.first;
        if (first is Map<String, dynamic>) {
          final c = first['c'];
          if (c is List && c.isNotEmpty) {
            return double.tryParse(c.first.toString());
          }
        }
      }
    }
    return null;
  }
}

void main() {
  runApp(const TradeSignalsV2App());
}

class TradeSignalsV2App extends StatelessWidget {
  const TradeSignalsV2App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'إشارات التداول v2',
      theme: ThemeData.dark(useMaterial3: true),
      home: const BtcHomeScreen(),
    );
  }
}

class BtcHomeScreen extends StatefulWidget {
  const BtcHomeScreen({super.key});

  @override
  State<BtcHomeScreen> createState() => _BtcHomeScreenState();
}

class _BtcHomeScreenState extends State<BtcHomeScreen> {
  final MarketApi _api = MarketApi();
  double? _price;
  String _source = '-';
  String _status = 'جاري الجلب...';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _status = 'جاري التحديث...';
    });

    final res = await _api.fetchBtcPrice();
    if (!mounted) return;

    setState(() {
      if (res.price != null) _price = res.price;
      _source = res.source;
      _status = res.status;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إشارات التداول v2'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Text(
                'BTC-USDT',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              if (_loading)
                const CircularProgressIndicator()
              else
                Text(
                  _price != null ? '\$${_price!.toStringAsFixed(2)}' : '--',
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                    color: Colors.greenAccent,
                  ),
                ),
              const SizedBox(height: 12),
              Text('المصدر: $_source'),
              const SizedBox(height: 8),
              Text(
                _status,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.white70),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loading ? null : _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('تحديث السعر'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
