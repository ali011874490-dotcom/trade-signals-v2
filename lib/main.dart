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
  final bool isPinned;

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
    this.isPinned = false,
  });

  TradeSignal copyWith({
    double? price,
    double? changePct,
    double? entry,
    double? stopLoss,
    double? tp1,
    double? tp2,
    String? side,
  }) {
    return TradeSignal(
      symbol: symbol,
      market: market,
      marketLabelAr: marketLabelAr,
      side: side ?? this.side,
      price: price ?? this.price,
      changePct: changePct ?? this.changePct,
      entry: entry ?? this.entry,
      stopLoss: stopLoss ?? this.stopLoss,
      tp1: tp1 ?? this.tp1,
      tp2: tp2 ?? this.tp2,
      strategyAr: strategyAr,
      isPinned: isPinned,
    );
  }
}

class SignalsHomeScreen extends StatefulWidget {
  const SignalsHomeScreen({super.key});

  @override
  State<SignalsHomeScreen> createState() => _SignalsHomeScreenState();
}

class _SignalsHomeScreenState extends State<SignalsHomeScreen> {
  // ضع هنا رابط market.json (على GitHub Pages/Raw) أو رابط Cloudflare Worker
  // مثال: 'https://ali011874490-dotcom.github.io/trade-signal-ai-clean/market.json'
  static const String marketJsonUrl = '';

  // اختياري: رابط Worker يقبل /api/v3/ticker/24hr
  static const String proxyBaseUrl = '';

  bool isArabic = true;
  bool isProUnlocked = true;
  bool isLoading = false;
  bool isFallback = true;
  String selectedFilter = 'ALL'; // ALL, BINANCE, GOLD, FOREX
  String searchQuery = '';
  String statusNote = '';

  static const Set<String> _excludedQuoteSuffixes = {
    'UPUSDT',
    'DOWNUSDT',
    'BULLUSDT',
    'BEARUSDT',
  };

  List<TradeSignal> signals = _defaultFallbackSignals();

  static List<TradeSignal> _defaultFallbackSignals() {
    const seededBinance = [
      ('BTC/USDT', 'LONG', 49785.0, 1.45, 'إعادة اختبار دعم 1H', true),
      ('ETH/USDT', 'LONG', 1593.0, 0.90, 'تأكيد قاع أعلى 4H', true),
      ('BNB/USDT', 'LONG', 540.0, 1.12, 'زخم 24H + إدارة مخاطرة', false),
      ('SOL/USDT', 'LONG', 148.0, 2.35, 'اختراق نطاق فرعي', false),
      ('XRP/USDT', 'SHORT', 1.42, -3.10, 'ارتداد هابط قرب مقاومة', false),
      ('ADA/USDT', 'LONG', 0.62, 0.78, 'تجميع فوق الدعم', false),
      ('DOGE/USDT', 'LONG', 0.195, 1.85, 'سيولة لحظية', false),
      ('PEPE/USDT', 'SHORT', 0.0000124, -4.40, 'ارتداد هابط بعد هبوط قوي', false),
    ];

    final list = <TradeSignal>[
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
        isPinned: true,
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
        isPinned: true,
      ),
    ];

    for (final item in seededBinance) {
      final (symbol, side, price, pct, strategy, pinned) = item;
      final isShort = side == 'SHORT';
      list.add(
        TradeSignal(
          symbol: symbol,
          market: 'BINANCE',
          marketLabelAr: 'Binance • احتياطي',
          side: side,
          price: price,
          changePct: pct,
          entry: price,
          stopLoss: isShort ? price * 1.025 : price * 0.975,
          tp1: isShort ? price * 0.97 : price * 1.03,
          tp2: isShort ? price * 0.94 : price * 1.065,
          strategyAr: strategy,
          isPinned: pinned,
        ),
      );
    }

    return list;
  }

  @override
  void initState() {
    super.initState();
    fetchLiveMarket();
  }

  TradeSignal _buildBinanceSignal({
    required String rawSymbol,
    required double price,
    required double changePct,
    required double quoteVolume,
    bool isPinned = false,
  }) {
    final base = rawSymbol.substring(0, rawSymbol.length - 4);
    final isShort = changePct <= -4.0;
    final side = isShort ? 'SHORT' : 'LONG';

    final volLabel = quoteVolume >= 1e9
        ? '${(quoteVolume / 1e9).toStringAsFixed(1)}B'
        : quoteVolume >= 1e6
            ? '${(quoteVolume / 1e6).toStringAsFixed(0)}M'
            : '${(quoteVolume / 1e3).toStringAsFixed(0)}K';

    return TradeSignal(
      symbol: '$base/USDT',
      market: 'BINANCE',
      marketLabelAr: 'Binance • سيولة $volLabel',
      side: side,
      price: price,
      changePct: changePct,
      entry: price,
      stopLoss: isShort ? price * 1.025 : price * 0.975,
      tp1: isShort ? price * 0.97 : price * 1.03,
      tp2: isShort ? price * 0.94 : price * 1.065,
      strategyAr: isShort ? 'ارتداد هابط بعد هبوط قوي' : 'زخم 24H + إدارة مخاطرة',
      isPinned: isPinned,
    );
  }

  List<TradeSignal>? _parseTickerList(dynamic decoded, List<TradeSignal> current) {
    if (decoded is! List) return null;

    final Map<String, TradeSignal> binanceMap = {};

    for (final item in decoded) {
      if (item is! Map) continue;
      final sym = (item['symbol']?.toString() ?? '').toUpperCase();
      if (!sym.endsWith('USDT') || sym.length <= 4) continue;
      if (_excludedQuoteSuffixes.any((s) => sym.endsWith(s))) continue;

      final price = double.tryParse(item['lastPrice']?.toString() ?? '') ?? 0;
      if (price <= 0) continue;
      final pct = double.tryParse(item['priceChangePercent']?.toString() ?? '') ?? 0;
      final quoteVol = double.tryParse(item['quoteVolume']?.toString() ?? '') ?? 0;

      binanceMap[sym] = _buildBinanceSignal(
        rawSymbol: sym,
        price: price,
        changePct: pct,
        quoteVolume: quoteVol,
        isPinned: sym == 'BTCUSDT' || sym == 'ETHUSDT',
      );
    }

    if (binanceMap.isEmpty) return null;

    final nonBinance = current.where((s) => s.market != 'BINANCE').toList();

    final List<TradeSignal> orderedBinance = [];
    if (binanceMap.containsKey('BTCUSDT')) {
      orderedBinance.add(binanceMap.remove('BTCUSDT')!);
    }
    if (binanceMap.containsKey('ETHUSDT')) {
      orderedBinance.add(binanceMap.remove('ETHUSDT')!);
    }

    final rest = binanceMap.values.toList()
      ..sort((a, b) => a.symbol.compareTo(b.symbol));
    orderedBinance.addAll(rest);

    return [...nonBinance, ...orderedBinance];
  }

  Future<List<TradeSignal>?> _tryMarketJson() async {
    final cleanUrl = marketJsonUrl.trim();
    if (cleanUrl.isEmpty) return null;
    final res = await http.get(Uri.parse(cleanUrl)).timeout(const Duration(seconds: 9));
    if (res.statusCode != 200) return null;

    final decoded = jsonDecode(res.body);
    if (decoded is Map && decoded['tickers'] is List) {
      return _parseTickerList(decoded['tickers'], signals);
    }
    if (decoded is Map && decoded['signals'] is List) {
      final rawList = decoded['signals'] as List;
      final parsed = <TradeSignal>[];
      for (final item in rawList) {
        if (item is! Map) continue;
        final sym = (item['symbol']?.toString() ?? '').trim();
        if (sym.isEmpty) continue;
        final market = (item['market']?.toString() ?? 'BINANCE').toUpperCase();
        final price = (item['price'] as num?)?.toDouble() ?? 0;
        if (price <= 0) continue;
        final pct = (item['changePct'] as num?)?.toDouble() ?? 0;
        final side = (item['side']?.toString() ?? 'LONG').toUpperCase();
        parsed.add(
          TradeSignal(
            symbol: sym,
            market: market,
            marketLabelAr: item['marketLabelAr']?.toString() ?? market,
            side: side,
            price: price,
            changePct: pct,
            entry: (item['entry'] as num?)?.toDouble() ?? price,
            stopLoss: (item['stopLoss'] as num?)?.toDouble() ?? price * 0.975,
            tp1: (item['tp1'] as num?)?.toDouble() ?? price * 1.03,
            tp2: (item['tp2'] as num?)?.toDouble() ?? price * 1.065,
            strategyAr: item['strategyAr']?.toString() ?? 'إشارة محدّثة',
            isPinned: item['isPinned'] == true,
          ),
        );
      }
      return parsed.isEmpty ? null : parsed;
    }
    return _parseTickerList(decoded, signals);
  }

  Future<List<TradeSignal>?> _tryBinanceAll(Uri uri) async {
    final res = await http.get(uri).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;
    return _parseTickerList(jsonDecode(res.body), signals);
  }

  Future<List<TradeSignal>?> _tryCoinGeckoFallback() async {
    final uri = Uri.parse(
      'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum&vs_currencies=usd&include_24hr_change=true',
    );
    final res = await http.get(uri).timeout(const Duration(seconds: 7));
    if (res.statusCode != 200) return null;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map) return null;

    final btcPrice = (decoded['bitcoin']?['usd'] as num?)?.toDouble();
    final btcPct = (decoded['bitcoin']?['usd_24h_change'] as num?)?.toDouble();
    final ethPrice = (decoded['ethereum']?['usd'] as num?)?.toDouble();
    final ethPct = (decoded['ethereum']?['usd_24h_change'] as num?)?.toDouble();

    if (btcPrice == null && ethPrice == null) return null;

    return signals.map((s) {
      if (s.symbol == 'BTC/USDT' && btcPrice != null) {
        return s.copyWith(price: btcPrice, changePct: btcPct ?? s.changePct);
      }
      if (s.symbol == 'ETH/USDT' && ethPrice != null) {
        return s.copyWith(price: ethPrice, changePct: ethPct ?? s.changePct);
      }
      return s;
    }).toList();
  }

  Future<void> fetchLiveMarket() async {
    setState(() {
      isLoading = true;
      statusNote = '';
    });

    List<TradeSignal>? updated;
    String sourceName = '';
    String lastError = '';

    final providers = <Future<List<TradeSignal>?> Function()>[
      if (marketJsonUrl.trim().isNotEmpty) _tryMarketJson,
      if (proxyBaseUrl.trim().isNotEmpty)
        () => _tryBinanceAll(Uri.parse('${proxyBaseUrl.trim()}/api/v3/ticker/24hr')),
      () => _tryBinanceAll(Uri.parse('https://data-api.binance.vision/api/v3/ticker/24hr')),
      () => _tryBinanceAll(Uri.parse('https://api.binance.com/api/v3/ticker/24hr')),
      _tryCoinGeckoFallback,
    ];

    final labels = <String>[
      if (marketJsonUrl.trim().isNotEmpty) 'market.json',
      if (proxyBaseUrl.trim().isNotEmpty) 'Worker Proxy',
      'Binance Vision',
      'Binance API',
      'CoinGecko',
    ];

    for (int i = 0; i < providers.length; i++) {
      try {
        final res = await providers[i]();
        if (res != null && res.isNotEmpty) {
          updated = res;
          sourceName = labels[i];
          break;
        }
      } catch (e) {
        lastError = e.toString();
      }
    }

    if (!mounted) return;

    if (updated != null) {
      final binanceCount = updated.where((s) => s.market == 'BINANCE').length;
      setState(() {
        signals = updated!;
        isFallback = sourceName == 'CoinGecko';
        statusNote = isArabic
            ? 'تم التحديث من $sourceName • أزواج بينانس: $binanceCount'
            : 'Updated via $sourceName • Binance pairs: $binanceCount';
      });
    } else {
      setState(() {
        isFallback = true;
        statusNote = isArabic
            ? 'تعذر الاتصال المباشر (${lastError.isEmpty ? 'DNS blocked' : lastError})'
            : 'Connection failed';
      });
    }

    setState(() => isLoading = false);
  }

  List<TradeSignal> get filteredSignals {
    final q = searchQuery.trim().toLowerCase();
    final matches = signals.where((s) {
      final matchesFilter = selectedFilter == 'ALL' || s.market == selectedFilter;
      final matchesQuery = q.isEmpty || s.symbol.toLowerCase().contains(q);
      return matchesFilter && matchesQuery;
    }).toList();

    if (q.isEmpty && matches.length > 150) {
      return matches.take(150).toList();
    }
    return matches;
  }

  String _fmt(double v, {bool isForex = false}) {
    if (isForex) return v.toStringAsFixed(4);
    if (v >= 100) return v.toStringAsFixed(2);
    if (v >= 1) return v.toStringAsFixed(4);
    return v.toStringAsFixed(6);
  }

  @override
  Widget build(BuildContext context) {
    final list = filteredSignals;
    final binanceTotal = signals.where((s) => s.market == 'BINANCE').length;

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
                    ? 'ابحث في عملات بينانس (BTC, SOL, PEPE...)'
                    : 'Search Binance pairs (BTC, SOL, PEPE...)',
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
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Row(
                children: [
                  _filterChip('ALL', isArabic ? 'الكل (${signals.length})' : 'All'),
                  const SizedBox(width: 8),
                  _filterChip('BINANCE', 'BINANCE ($binanceTotal)'),
                  const SizedBox(width: 8),
                  _filterChip('GOLD', isArabic ? 'الذهب' : 'GOLD'),
                  const SizedBox(width: 8),
                  _filterChip('FOREX', 'FOREX'),
                  const SizedBox(width: 12),
                ],
              ),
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
                Flexible(
                  child: Text(
                    '${s.symbol} • ${s.marketLabelAr}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                const SizedBox(width: 8),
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
