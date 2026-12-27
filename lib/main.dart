import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const TradeSignalApp());
}

class TradeSignalApp extends StatelessWidget {
  const TradeSignalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'إشارات التداول - V2',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0B0F14),
        cardColor: const Color(0xFF131A22),
      ),
      home: const SignalsHomeScreen(),
    );
  }
}

class TradeSignal {
  final String symbol;
  final String market; // BINANCE, GOLD, FOREX
  final String marketLabelAr;
  final String side; // LONG, SHORT
  final double price;
  final double changePct;
  final double entry;
  final double stopLoss;
  final double tp1;
  final double tp2;
  final String strategyAr;

  const TradeSignal({
    required this.symbol,
    required this.market,
    required this.marketLabelAr,
    required this.side,
    required this.price,
    required this.changePct,
    required this.entry,
    required this.stopLoss,
    required this.tp1,
    required this.tp2,
    required this.strategyAr,
  });

  TradeSignal copyWith({double? price, double? changePct}) {
    return TradeSignal(
      symbol: symbol,
      market: market,
      marketLabelAr: marketLabelAr,
      side: side,
      price: price ?? this.price,
      changePct: changePct ?? this.changePct,
      entry: entry,
      stopLoss: stopLoss,
      tp1: tp1,
      tp2: tp2,
      strategyAr: strategyAr,
    );
  }
}

class SignalsHomeScreen extends StatefulWidget {
  const SignalsHomeScreen({super.key});

  @override
  State<SignalsHomeScreen> createState() => _SignalsHomeScreenState();
}

class _SignalsHomeScreenState extends State<SignalsHomeScreen> {
  static const String proxyBaseUrl = ''; // ضع رابط Worker/Proxy هنا إن وجد

  bool isArabic = true;
  bool isProUnlocked = true; // مفتوح بشكل دائم في النسخة الحالية
  bool isLoading = false;
  bool isFallback = true;
  String selectedFilter = 'ALL'; // ALL, BINANCE, GOLD, FOREX
  String searchQuery = '';
  String statusNote = '';

  List<TradeSignal> signals = [
    const TradeSignal(
      symbol: 'BTC/USDT',
      market: 'BINANCE',
      marketLabelAr: 'Binance Spot',
      side: 'LONG',
      price: 49785.0,
      changePct: 1.45,
      entry: 49500.0,
      stopLoss: 48200.0,
      tp1: 51500.0,
      tp2: 53800.0,
      strategyAr: 'إعادة اختبار دعم 1H',
    ),
    const TradeSignal(
      symbol: 'ETH/USDT',
      market: 'BINANCE',
      marketLabelAr: 'Binance Spot',
      side: 'LONG',
      price: 1593.0,
      changePct: 0.90,
      entry: 1575.0,
      stopLoss: 1510.0,
      tp1: 1665.0,
      tp2: 1740.0,
      strategyAr: 'تأكيد قاع أعلى 4H',
    ),
    const TradeSignal(
      symbol: 'XAU/USD',
      market: 'GOLD',
      marketLabelAr: 'الذهب',
      side: 'LONG',
      price: 3637.0,
      changePct: 0.42,
      entry: 3605.0,
      stopLoss: 3580.0,
      tp1: 3660.0,
      tp2: 3690.0,
      strategyAr: 'تداول نطاقي (Range)',
    ),
    const TradeSignal(
      symbol: 'EUR/USD',
      market: 'FOREX',
      marketLabelAr: 'اليورو / دولار',
      side: 'SHORT',
      price: 1.0710,
      changePct: -0.28,
      entry: 1.0740,
      stopLoss: 1.0825,
      tp1: 1.0650,
      tp2: 1.0580,
      strategyAr: 'بيع مع إعادة اختبار المقاومة',
    ),
  ];

  @override
  void initState() {
    super.initState();
    fetchLiveMarket();
  }

  Future<void> fetchLiveMarket() async {
    setState(() {
      isLoading = true;
      statusNote = '';
    });

    try {
      final uri = proxyBaseUrl.isNotEmpty
          ? Uri.parse('$proxyBaseUrl/api/v3/ticker/24hr')
          : Uri.parse('https://api.binance.com/api/v3/ticker/24hr');

      final res = await http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) {
        throw Exception('HTTP ${res.statusCode}');
      }

      final decoded = jsonDecode(res.body);
      if (decoded is! List) {
        throw Exception('Invalid response format');
      }

      final Map<String, Map<String, double>> bySymbol = {};
      for (final item in decoded) {
        if (item is Map) {
          final sym = item['symbol']?.toString() ?? '';
          if (sym == 'BTCUSDT' || sym == 'ETHUSDT') {
            bySymbol[sym] = {
              'price': double.tryParse(item['lastPrice']?.toString() ?? '') ?? 0,
              'pct': double.tryParse(item['priceChangePercent']?.toString() ?? '') ?? 0,
            };
          }
        }
      }

      if (bySymbol.isEmpty) {
        throw Exception('No target tickers');
      }

      setState(() {
        signals = signals.map((s) {
          if (s.symbol == 'BTC/USDT' && bySymbol.containsKey('BTCUSDT')) {
            final d = bySymbol['BTCUSDT']!;
            return s.copyWith(price: d['price'], changePct: d['pct']);
          }
          if (s.symbol == 'ETH/USDT' && bySymbol.containsKey('ETHUSDT')) {
            final d = bySymbol['ETHUSDT']!;
            return s.copyWith(price: d['price'], changePct: d['pct']);
          }
          return s;
        }).toList();
        isFallback = false;
        statusNote = isArabic ? 'تم تحديث Binance مباشرة' : 'Binance updated';
      });
    } catch (e) {
      setState(() {
        isFallback = true;
        statusNote = isArabic
            ? 'تعذر الاتصال المباشر (${e.toString()})'
            : 'Live fetch failed';
      });
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  List<TradeSignal> get filteredSignals {
    return signals.where((s) {
      final matchesFilter = selectedFilter == 'ALL' || s.market == selectedFilter;
      final q = searchQuery.trim().toLowerCase();
      final matchesQuery = q.isEmpty || s.symbol.toLowerCase().contains(q);
      return matchesFilter && matchesQuery;
    }).toList();
  }

  String _fmt(double v, {bool isForex = false}) {
    return isForex ? v.toStringAsFixed(4) : v.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final list = filteredSignals;
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B0F14),
          elevation: 0,
          title: Text(
            isArabic ? 'إشارات التداول - V2' : 'Trade Signals - V2',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            TextButton(
              onPressed: () => setState(() => isArabic = !isArabic),
              child: Text(isArabic ? 'EN' : 'AR'),
            ),
            Icon(
              isProUnlocked ? Icons.verified : Icons.lock,
              color: isProUnlocked ? Colors.greenAccent : Colors.amber,
            ),
            IconButton(
              onPressed: isLoading ? null : fetchLiveMarket,
              icon: isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Text(
              isFallback
                  ? (isArabic
                      ? 'وضع البيانات الاحتياطية (تأكد من الاتصال)'
                      : 'Fallback mode (check connection)')
                  : (isArabic ? 'بيانات حية مفعّلة' : 'Live feed active'),
              style: TextStyle(
                color: isFallback ? Colors.amber : Colors.greenAccent,
                fontSize: 12,
              ),
            ),
            if (statusNote.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 8),
                child: Text(
                  statusNote,
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ),
            TextField(
              onChanged: (v) => setState(() => searchQuery = v),
              decoration: InputDecoration(
                hintText: isArabic
                    ? 'ابحث في عملات بينانس (BTC, ETH, XAU...)'
                    : 'Search pairs (BTC, ETH, XAU...)',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: const Color(0xFF131A22),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                _filterChip('ALL', isArabic ? 'الكل (${signals.length})' : 'All'),
                _filterChip('BINANCE', 'BINANCE'),
                _filterChip('GOLD', isArabic ? 'الذهب' : 'GOLD'),
                _filterChip('FOREX', 'FOREX'),
              ],
            ),
            const SizedBox(height: 12),
            ...list.map(_buildSignalCard),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final active = selectedFilter == key;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      onSelected: (_) => setState(() => selectedFilter = key),
    );
  }

  Widget _buildSignalCard(TradeSignal s) {
    final isLong = s.side == 'LONG';
    final isForex = s.market == 'FOREX';
    final sideColor = isLong ? Colors.greenAccent : Colors.redAccent;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: sideColor.withOpacity(0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${s.symbol} • ${s.marketLabelAr}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: sideColor.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isLong ? 'شراء (LONG)' : 'بيع (SHORT)',
                    style: TextStyle(color: sideColor, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${s.changePct >= 0 ? '+' : ''}${s.changePct.toStringAsFixed(2)}%',
                  style: TextStyle(
                    color: s.changePct >= 0 ? Colors.greenAccent : Colors.redAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'السعر الحالي: ${_fmt(s.price, isForex: isForex)}',
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
            const Divider(height: 18),
            Text(
              'الدخول: ${_fmt(s.entry, isForex: isForex)}   |   الوقف: ${_fmt(s.stopLoss, isForex: isForex)}',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              'الأهداف: TP1 ${_fmt(s.tp1, isForex: isForex)}  /  TP2 ${_fmt(s.tp2, isForex: isForex)}',
              style: const TextStyle(color: Colors.greenAccent, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Text(
              'الاستراتيجية: ${s.strategyAr}',
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
