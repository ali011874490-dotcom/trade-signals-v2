import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String kBinance24hrUrl = 'https://api.binance.com/api/v3/ticker/24hr';
const String kCoinGeckoUrl =
    'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum,solana,binancecoin,ripple,cardano,dogecoin&vs_currencies=usd&include_24hr_change=true';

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
  final String market;
  final String action;
  final double price;
  final double entry;
  final double stopLoss;
  final double target1;
  final double change24h;
  final bool isPro;

  SignalItem({
    required this.symbol,
    required this.name,
    required this.market,
    required this.action,
    required this.price,
    required this.entry,
    required this.stopLoss,
    required this.target1,
    required this.change24h,
    this.isPro = false,
  });
}

class _TickerRow {
  final String base;
  final double price;
  final double volume;
  final double change;

  _TickerRow({
    required this.base,
    required this.price,
    required this.volume,
    required this.change,
  });
}

class SignalsHomePage extends StatefulWidget {
  const SignalsHomePage({super.key});

  @override
  State<SignalsHomePage> createState() => _SignalsHomePageState();
}

class _SignalsHomePageState extends State<SignalsHomePage> {
  bool _isLoading = false;
  bool _isProUnlocked = false;
  bool _isArabic = true;
  String _selectedMarket = 'ALL';
  String _searchQuery = '';
  String _status = 'جاهز للتحديث';
  int _binanceTotalCount = 0;
  DateTime? _lastUpdated;

  List<SignalItem> _signals = _fallbackSignals();

  static List<SignalItem> _fallbackSignals() => [
        SignalItem(
          symbol: 'BTC/USDT',
          name: 'Binance Spot',
          market: 'CRYPTO',
          action: 'شراء (LONG)',
          price: 94250.0,
          entry: 94000.0,
          stopLoss: 92500.0,
          target1: 96800.0,
          change24h: 2.1,
          isPro: false,
        ),
        SignalItem(
          symbol: 'ETH/USDT',
          name: 'Binance Spot',
          market: 'CRYPTO',
          action: 'شراء (LONG)',
          price: 3320.0,
          entry: 3300.0,
          stopLoss: 3230.0,
          target1: 3450.0,
          change24h: 1.4,
          isPro: true,
        ),
        SignalItem(
          symbol: 'XAU/USD',
          name: 'الذهب',
          market: 'GOLD',
          action: 'شراء (LONG)',
          price: 2635.5,
          entry: 2630.0,
          stopLoss: 2612.0,
          target1: 2665.0,
          change24h: 0.65,
          isPro: true,
        ),
        SignalItem(
          symbol: 'EUR/USD',
          name: 'اليورو / دولار',
          market: 'FOREX',
          action: 'بيع (SHORT)',
          price: 1.0420,
          entry: 1.0440,
          stopLoss: 1.0490,
          target1: 1.0360,
          change24h: -0.32,
          isPro: true,
        ),
      ];

  @override
  void initState() {
    super.initState();
    _refreshPrices();
  }

  SignalItem _buildCryptoSignal({
    required String base,
    required double price,
    required double change24h,
  }) {
    final isLong = change24h >= 0;
    return SignalItem(
      symbol: '$base/USDT',
      name: 'Binance',
      market: 'CRYPTO',
      action: isLong
          ? (_isArabic ? 'شراء (LONG)' : 'LONG')
          : (_isArabic ? 'بيع (SHORT)' : 'SHORT'),
      price: price,
      entry: price,
      stopLoss: isLong ? price * 0.98 : price * 1.02,
      target1: isLong ? price * 1.03 : price * 0.97,
      change24h: change24h,
      isPro: base != 'BTC',
    );
  }

  Future<List<SignalItem>?> _fetchBinanceAllUsdt() async {
    final res = await http
        .get(Uri.parse(kBinance24hrUrl))
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return null;

    final decoded = jsonDecode(res.body);
    if (decoded is! List) return null;

    final usdtTickers = <_TickerRow>[];
    for (final row in decoded) {
      if (row is! Map) continue;
      final sym = (row['symbol'] ?? '').toString();
      if (!sym.endsWith('USDT')) continue;
      if (sym.endsWith('UPUSDT') ||
          sym.endsWith('DOWNUSDT') ||
          sym.endsWith('BULLUSDT') ||
          sym.endsWith('BEARUSDT')) {
        continue;
      }
      final lastPrice = double.tryParse((row['lastPrice'] ?? '').toString());
      final quoteVol =
          double.tryParse((row['quoteVolume'] ?? '').toString()) ?? 0;
      final changePct =
          double.tryParse((row['priceChangePercent'] ?? '').toString()) ?? 0;
      if (lastPrice == null || lastPrice <= 0) continue;

      usdtTickers.add(
        _TickerRow(
          base: sym.substring(0, sym.length - 4),
          price: lastPrice,
          volume: quoteVol,
          change: changePct,
        ),
      );
    }

    if (usdtTickers.isEmpty) return null;

    usdtTickers.sort((a, b) => b.volume.compareTo(a.volume));
    _binanceTotalCount = usdtTickers.length;

    final cryptoSignals = usdtTickers
        .take(120)
        .map(
          (t) => _buildCryptoSignal(
            base: t.base,
            price: t.price,
            change24h: t.change,
          ),
        )
        .toList();

    final nonCrypto = _fallbackSignals()
        .where((s) => s.market == 'GOLD' || s.market == 'FOREX')
        .toList();

    return [...cryptoSignals, ...nonCrypto];
  }

  Future<List<SignalItem>?> _fetchCoinGeckoFallback() async {
    final res = await http
        .get(Uri.parse(kCoinGeckoUrl))
        .timeout(const Duration(seconds: 7));
    if (res.statusCode != 200) return null;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map) return null;

    const mapIds = {
      'bitcoin': 'BTC',
      'ethereum': 'ETH',
      'solana': 'SOL',
      'binancecoin': 'BNB',
      'ripple': 'XRP',
      'cardano': 'ADA',
      'dogecoin': 'DOGE',
    };

    final items = <SignalItem>[];
    mapIds.forEach((id, base) {
      final entry = decoded[id];
      if (entry is Map) {
        final price = (entry['usd'] as num?)?.toDouble();
        final change = (entry['usd_24h_change'] as num?)?.toDouble() ?? 0;
        if (price != null && price > 0) {
          items.add(
            _buildCryptoSignal(base: base, price: price, change24h: change),
          );
        }
      }
    });

    if (items.isEmpty) return null;
    final nonCrypto = _fallbackSignals()
        .where((s) => s.market == 'GOLD' || s.market == 'FOREX')
        .toList();
    return [...items, ...nonCrypto];
  }

  Future<void> _refreshPrices() async {
    setState(() {
      _isLoading = true;
      _status = _isArabic
          ? 'جاري جلب عملات بينانس...'
          : 'Fetching Binance pairs...';
    });

    List<SignalItem>? loaded;
    String nextStatus;

    try {
      loaded = await _fetchBinanceAllUsdt();
    } catch (_) {
      loaded = null;
    }

    if (loaded != null && loaded.isNotEmpty) {
      nextStatus = _isArabic
          ? 'بينانس مباشر: $_binanceTotalCount زوج USDT (أعلى 120)'
          : 'Binance live: $_binanceTotalCount USDT pairs (top 120)';
    } else {
      try {
        loaded = await _fetchCoinGeckoFallback();
      } catch (_) {
        loaded = null;
      }
      if (loaded != null && loaded.isNotEmpty) {
        nextStatus = _isArabic
            ? 'تعذر بينانس — تم التبديل إلى CoinGecko'
            : 'Binance blocked — using CoinGecko';
      } else {
        loaded = _fallbackSignals();
        nextStatus = _isArabic
            ? 'وضع البيانات الاحتياطية (تأكد من الاتصال)'
            : 'Fallback data mode (check connection)';
      }
    }

    if (!mounted) return;
    setState(() {
      _signals = loaded!;
      _status = nextStatus;
      _lastUpdated = DateTime.now();
      _isLoading = false;
    });
  }

  void _openProDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161B22),
        title: Text(_isArabic ? 'تفعيل نسخة PRO' : 'Unlock PRO'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _isArabic
                  ? 'أدخل رمز التفعيل التجريبي (PRO2026) لفتح جميع العملات والذهب والفوركس.'
                  : 'Enter demo code (PRO2026) to unlock all pairs.',
              style: const TextStyle(fontSize: 13, color: Colors.white70),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: 'PRO2026',
                filled: true,
                fillColor: const Color(0xFF0D1117),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_isArabic ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().toUpperCase() == 'PRO2026') {
                setState(() => _isProUnlocked = true);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      _isArabic ? 'تم تفعيل PRO بنجاح' : 'PRO unlocked',
                    ),
                  ),
                );
              }
            },
            child: Text(_isArabic ? 'تفعيل' : 'Unlock'),
          ),
        ],
      ),
    );
  }

  List<SignalItem> get _filteredSignals {
    return _signals.where((s) {
      final matchesMarket =
          _selectedMarket == 'ALL' || s.market == _selectedMarket;
      final q = _searchQuery.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          s.symbol.toLowerCase().contains(q) ||
          s.name.toLowerCase().contains(q);
      return matchesMarket && matchesQuery;
    }).toList();
  }

  int _decimalsFor(String symbol, double price) {
    if (symbol.contains('EUR')) return 4;
    if (price < 0.01) return 6;
    if (price < 1) return 4;
    return 2;
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredSignals;

    return Directionality(
      textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isArabic ? 'إشارات التداول - V2' : 'Trade Signals - V2'),
          actions: [
            TextButton(
              onPressed: () => setState(() => _isArabic = !_isArabic),
              child: Text(
                _isArabic ? 'EN' : 'AR',
                style: const TextStyle(color: Colors.amber),
              ),
            ),
            IconButton(
              onPressed: _openProDialog,
              icon: Icon(
                _isProUnlocked ? Icons.verified : Icons.lock_open,
                color: _isProUnlocked ? Colors.greenAccent : Colors.amber,
              ),
            ),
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFF161B22),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _status,
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (_lastUpdated != null)
                    Text(
                      '${_lastUpdated!.hour.toString().padLeft(2, '0')}:${_lastUpdated!.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: TextField(
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: _isArabic
                      ? 'ابحث في عملات بينانس (BTC, SOL, PEPE)...'
                      : 'Search Binance pairs (BTC, SOL, PEPE)...',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  filled: true,
                  fillColor: const Color(0xFF161B22),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  _marketChip('ALL', _isArabic ? 'الكل (${items.length})' : 'ALL'),
                  const SizedBox(width: 8),
                  _marketChip('CRYPTO', 'BINANCE'),
                  const SizedBox(width: 8),
                  _marketChip('GOLD', _isArabic ? 'الذهب' : 'GOLD'),
                  const SizedBox(width: 8),
                  _marketChip('FOREX', 'FOREX'),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshPrices,
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final s = items[index];
                    final locked = s.isPro && !_isProUnlocked;
                    final isBuy =
                        s.action.contains('شراء') || s.action.contains('LONG');
                    final color = isBuy ? Colors.greenAccent : Colors.redAccent;
                    final decimals = _decimalsFor(s.symbol, s.price);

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
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    s.action,
                                    style: TextStyle(
                                      color: color,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${_isArabic ? 'السعر الحالي' : 'Current'}: ${s.price.toStringAsFixed(decimals)}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: Colors.white70,
                                  ),
                                ),
                                Text(
                                  '${s.change24h >= 0 ? '+' : ''}${s.change24h.toStringAsFixed(2)}%',
                                  style: TextStyle(
                                    color: s.change24h >= 0
                                        ? Colors.greenAccent
                                        : Colors.redAccent,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20, color: Colors.white12),
                            if (locked)
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _isArabic
                                        ? 'إشارة PRO مقفلة'
                                        : 'PRO signal locked',
                                    style: const TextStyle(color: Colors.amber),
                                  ),
                                  ElevatedButton(
                                    onPressed: _openProDialog,
                                    child: Text(
                                      _isArabic ? 'فتح PRO' : 'Unlock PRO',
                                    ),
                                  ),
                                ],
                              )
                            else
                              Wrap(
                                spacing: 14,
                                runSpacing: 8,
                                children: [
                                  Text(
                                    '${_isArabic ? 'الدخول' : 'Entry'}: ${s.entry.toStringAsFixed(decimals)}',
                                  ),
                                  Text(
                                    '${_isArabic ? 'الوقف' : 'SL'}: ${s.stopLoss.toStringAsFixed(decimals)}',
                                    style: const TextStyle(
                                      color: Colors.redAccent,
                                    ),
                                  ),
                                  Text(
                                    '${_isArabic ? 'الهدف' : 'TP1'}: ${s.target1.toStringAsFixed(decimals)}',
                                    style: const TextStyle(
                                      color: Colors.greenAccent,
                                    ),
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
      ),
    );
  }

  Widget _marketChip(String value, String label) {
    final selected = _selectedMarket == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _selectedMarket = value),
    );
  }
}
