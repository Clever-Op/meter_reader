import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud.dart';
import 'logic.dart';
import 'models.dart';
import 'push.dart';

final ValueNotifier<String> langNotifier = ValueNotifier<String>('ar');

class Store extends ChangeNotifier {
  Store(this.prefs) : cloud = Cloud(prefs) {
    lang = prefs.getString('lang') ?? 'ar';
    langNotifier.value = lang;
    _loadCache();
  }
  final SharedPreferences prefs;
  final Cloud cloud;

  String lang = 'ar';
  Profile? me;
  Business? business;
  Settings settings = Settings();
  List<Customer> customers = [];
  List<Profile> readers = [];
  List<FuelRec> fuel = [];
  List<ExpenseRec> expenses = [];
  List<Payment> payments = [];
  List<Closing> closings = [];
  List<BoxRec> boxes = [];
  List<Business> adminBiz = [];
  List<Map<String, dynamic>> queue = [];
  List<Map<String, dynamic>> photoQueue = []; // photos whose upload failed, retried on every sync
  bool syncing = false, offline = false;
  DateTime? lastSync;

  bool get loggedIn => cloud.hasSession && me != null;
  bool get isOwner => me?.role == 'owner';
  bool get isAdmin => me?.role == 'admin';
  bool get blocked => !isAdmin && business != null && !business!.usable;
  String nameOf(String? id) {
    if (id == null) return '-';
    if (id == me?.id) return me!.username;
    for (final p in readers) {
      if (p.id == id) return p.username;
    }
    return '-';
  }

  Future<void> setLang(String l) async {
    lang = l;
    langNotifier.value = l;
    notifyListeners();
    await prefs.setString('lang', l);
  }

  // ---------- cache ----------
  void _loadCache() {
    try {
      final c = prefs.getString('cache');
      if (c != null) {
        final j = jsonDecode(c);
        me = j['me'] == null ? null : Profile.fromJson(j['me']);
        business = j['business'] == null ? null : Business.fromJson(j['business']);
        settings = Settings.fromJson(j['settings'] ?? {});
        readers = [for (final p in j['readers'] ?? []) Profile.fromJson(p)];
        fuel = [for (final p in j['fuel'] ?? []) FuelRec.fromJson(p)];
        expenses = [for (final p in j['expenses'] ?? []) ExpenseRec.fromJson(p)];
        customers = [for (final p in j['customers'] ?? []) Customer.fromJson(p)];
        payments = [for (final p in j['payments'] ?? []) Payment.fromJson(p)];
        closings = [for (final p in j['closings'] ?? []) Closing.fromJson(p)];
        boxes = [for (final p in j['boxes'] ?? []) BoxRec.fromJson(p)];
        final rs = [for (final p in j['readings'] ?? []) ReadingRec.fromJson(p)];
        _attach(rs);
      }
      _attachPay();
      final q = prefs.getString('queue');
      if (q != null) queue = List<Map<String, dynamic>>.from(jsonDecode(q));
      final pq = prefs.getString('photoq');
      if (pq != null) photoQueue = List<Map<String, dynamic>>.from(jsonDecode(pq));
      _applyQueue();
    } catch (_) {}
  }

  void _attach(List<ReadingRec> rs) {
    final m = {for (final c in customers) c.id: c};
    for (final c in customers) {
      c.readings = [];
    }
    for (final r in rs) {
      m[r.customerId]?.readings.add(r);
    }
    for (final c in customers) {
      c.readings.sort((a, b) => b.date.compareTo(a.date));
    }
  }

  void _attachPay() {
    final m = {for (final c in customers) c.id: c};
    for (final c in customers) {
      c.payments = [];
    }
    for (final p in payments) {
      m[p.customerId]?.payments.add(p);
    }
    for (final c in customers) {
      c.payments.sort((a, b) => b.date.compareTo(a.date));
    }
  }

  double get totalBilled => customers.fold(0.0, (a, c) => a + c.openingBalance + c.billed);
  double get totalPaid => customers.fold(0.0, (a, c) => a + c.paid);
  double get totalDue => customers.fold(0.0, (a, c) => a + (c.balance > 0 ? c.balance : 0));

  Future<String?> addPayment(Customer c, double amount, String currency, String note) async {
    final p = Payment(
        id: newId(), customerId: c.id, amount: amount, currency: currency, rate: settings.lbpRate,
        base: toBase(amount, currency, settings.lbpRate, settings.usd), date: DateTime.now(), note: note);
    final e = await _w(await cloud.post('/rest/v1/payments', {...p.toJson(), 'owner_id': me!.ownerId, 'created_by': me!.id}));
    if (e == null) {
      await audit('add', 'payment', p.id, {'customer': c.name, 'amount': amount, 'currency': currency});
      await sync();
    }
    return e;
  }

  Future<String?> deletePayment(Payment p) async {
    final e = await _w(await cloud.delete('/rest/v1/payments?id=eq.${p.id}'));
    if (e == null) {
      await audit('delete', 'payment', p.id, {'amount': p.amount, 'currency': p.currency});
      await sync();
    }
    return e;
  }

  /// Estimated diesel in the tank: opening stock + bought - kWh sold / (kWh per liter).
  double get dieselLeft {
    final bought = fuel.fold(0.0, (a, f) => a + f.liters);
    final kwh = customers.fold(0.0, (a, c) => a + c.readings.fold(0.0, (x, r) => x + r.kwh));
    return settings.tankOpening + bought - (settings.kwhPerLiter > 0 ? kwh / settings.kwhPerLiter : 0);
  }

  /// Short alert lines for the owner dashboard: (icon key, text, severity 0 info / 1 warn / 2 bad).
  List<(String, String, int)> get alerts {
    final out = <(String, String, int)>[];
    final b = business;
    if (b != null) {
      if (b.plan == 'trial' && b.trialEnds != null) {
        final d = b.trialEnds!.difference(DateTime.now()).inDays;
        out.add(('clock', d < 0 ? 'trial_over' : 'trial_left:$d', d <= 3 ? 2 : 1));
      }
      if (b.maxCustomers != null && customers.length >= b.maxCustomers! * 0.9) {
        out.add(('users', 'limit:${customers.length}/${b.maxCustomers}', customers.length >= b.maxCustomers! ? 2 : 1));
      }
    }
    if (fuel.isNotEmpty || settings.tankOpening > 0) {
      final left = dieselLeft;
      if (left < settings.tankAlert) out.add(('fuel', 'diesel_low:${left < 0 ? 0 : left.round()}', left < settings.tankAlert / 2 ? 2 : 1));
    }
    final abn = customers.where((c) => c.readings.isNotEmpty && isAbnormal(c.readings.first.kwh, [for (final r in c.readings.skip(1).take(6)) r.kwh]) && DateTime.now().difference(c.readings.first.date).inDays < 35).length;
    if (abn > 0) out.add(('alert', 'abn:$abn', 1));
    final late = customers.where((c) => c.balance > c.readings.fold(0.0, (a, r) => a > r.total ? a : r.total) * 1.5 && c.balance > 0.005).length;
    if (late > 0) out.add(('wallet', 'late:$late', 1));
    return out;
  }

  static String ym(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
  bool isClosed(DateTime d) => closings.any((c) => c.month == ym(d));

  /// Months that have readings or payments, newest first.
  List<String> get months {
    final s = <String>{};
    for (final c in customers) {
      for (final r in c.readings) {
        s.add(ym(r.date));
      }
      for (final p in c.payments) {
        s.add(ym(p.date));
      }
    }
    return s.toList()..sort((a, b) => b.compareTo(a));
  }

  Map<String, dynamic> monthSummary(String m) {
    double billed = 0, kwh = 0, collected = 0, fuelCost = 0, exp = 0;
    var n = 0;
    for (final c in customers) {
      for (final r in c.readings.where((r) => ym(r.date) == m)) {
        billed += r.total;
        kwh += r.kwh;
        n++;
      }
      for (final p in c.payments.where((p) => ym(p.date) == m)) {
        collected += p.base;
      }
    }
    for (final f in fuel.where((f) => ym(f.date) == m)) {
      fuelCost += f.cost;
    }
    for (final e in expenses.where((e) => ym(e.date) == m)) {
      exp += e.amount;
    }
    return {
      'readings': n, 'kwh': kwh, 'billed': billed, 'collected': collected, 'fuel_cost': fuelCost, 'expenses': exp,
      'profit': billed - fuelCost - exp, 'outstanding_total': totalDue, 'currency': settings.usd ? 'USD' : 'LBP',
    };
  }

  Future<String?> closeMonth(String m) async {
    final s = monthSummary(m);
    final e = await _w(await cloud.post('/rest/v1/month_closings', {'owner_id': me!.ownerId, 'month': m, 'summary': s, 'closed_by': me!.id}));
    if (e == null) {
      await audit('close', 'month', m, {'month': m, ...s});
      await sync();
    }
    return e;
  }

  Future<String?> reopenMonth(String m) async {
    final e = await _w(await cloud.delete('/rest/v1/month_closings?month=eq.$m'));
    if (e == null) {
      await audit('reopen', 'month', m, {'month': m});
      await sync();
    }
    return e;
  }

  Future<void> audit(String action, String entity, String? id, Map<String, dynamic> detail) async {
    if (me == null) return;
    try {
      await cloud.post('/rest/v1/audit_log', {'owner_id': me!.ownerId, 'user_id': me!.id, 'action': action, 'entity': entity, 'entity_id': id, 'detail': detail});
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> loadAudit() async {
    final r = await cloud.get('/rest/v1/audit_log?select=*&order=at.desc&limit=200');
    return r.ok ? List<Map<String, dynamic>>.from(r.body as List) : [];
  }

  /// Owner correction of a reading. Only the newest reading of a customer can be
  /// edited, so older bills never go out of sync. Every change is logged.
  Future<String?> editReading(Customer c, ReadingRec r, double value) async {
    // Fixed (flat) subscribers keep their amount; others are recalculated with the same fee, amp charge and discounts.
    final kwh = c.flat ? r.kwh : (value - r.previous < 0 ? 0.0 : value - r.previous);
    var total = r.total, disc = r.discount;
    if (!c.flat) {
      final fee = (r.total + r.discount) - r.kwh * r.price - r.ampCharge;
      final sub = kwh * r.price + r.ampCharge + (fee.abs() < 0.0001 ? 0.0 : fee);
      if (r.discounts.isNotEmpty) {
        total = applyDiscounts(sub, [for (final d in r.discounts) Disc(d['p'] == true, (d['v'] as num).toDouble())]);
      } else {
        total = sub - r.discount < 0 ? 0.0 : sub - r.discount;
      }
      disc = sub - total;
    }
    final e = await _w(await cloud.patch('/rest/v1/readings?id=eq.${r.id}', {'value': value, 'kwh': kwh, 'total': total, 'discount': disc}));
    if (e == null) {
      await audit('edit', 'reading', r.id, {'customer': c.name, 'old_value': r.value, 'new_value': value, 'old_total': r.total, 'new_total': total});
      await sync();
    }
    return e;
  }

  Future<String?> deleteReading(Customer c, ReadingRec r) async {
    final e = await _w(await cloud.delete('/rest/v1/readings?id=eq.${r.id}'));
    if (e == null) {
      await audit('delete', 'reading', r.id, {'customer': c.name, 'value': r.value, 'total': r.total});
      await sync();
    }
    return e;
  }

  Future<String?> importCustomers(List<Customer> list) async {
    final body = [for (final c in list) {...c.toJson(), 'owner_id': me!.ownerId}];
    for (var i = 0; i < body.length; i += 200) {
      final e = await _w(await cloud.post('/rest/v1/customers', body.sublist(i, i + 200 > body.length ? body.length : i + 200)));
      if (e != null) return e;
    }
    await audit('import', 'customers', null, {'count': list.length});
    await sync();
    return null;
  }

  void _applyQueue() {
    for (final q in queue) {
      final r = ReadingRec.fromJson(q['reading']);
      r.pending = true;
      final c = customers.where((x) => x.id == r.customerId).firstOrNull;
      if (c != null && !c.readings.any((x) => x.id == r.id)) {
        c.readings.insert(0, r);
        c.readings.sort((a, b) => b.date.compareTo(a.date));
      }
    }
  }

  Future<void> _saveCache() async {
    final rs = [for (final c in customers) for (final r in c.readings) if (!r.pending) r.toJson()];
    await prefs.setString(
        'cache',
        jsonEncode({
          'me': me?.toJson(), 'business': business?.toJson(), 'settings': settings.toJson(),
          'readers': [for (final p in readers) p.toJson()],
          'fuel': [for (final f in fuel) f.toJson()],
          'expenses': [for (final f in expenses) f.toJson()],
          'payments': [for (final f in payments) f.toJson()],
          'closings': [for (final f in closings) f.toJson()],
          'boxes': [for (final f in boxes) f.toJson()],
          'customers': [for (final c in customers) c.toJson()],
          'readings': rs,
        }));
  }

  Future<void> _saveQueue() => prefs.setString('queue', jsonEncode(queue));

  // ---------- auth ----------
  /// Wrong-password lockout on this device: 5 failures, then 30s, 60s, 2 min ... up to 15 min.
  int lockSecondsLeft() {
    final until = prefs.getInt('lock_until') ?? 0;
    final left = ((until - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
    return left > 0 ? left : 0;
  }

  Future<void> _loginFailed() async {
    final n = (prefs.getInt('fail_n') ?? 0) + 1;
    await prefs.setInt('fail_n', n);
    if (n >= 5) {
      final secs = (30 * (1 << (n - 5).clamp(0, 5))).clamp(30, 900);
      await prefs.setInt('lock_until', DateTime.now().millisecondsSinceEpoch + secs * 1000);
    }
  }

  Future<String?> login(String code, String user, String pass) async {
    final lock = lockSecondsLeft();
    if (lock > 0) return 'locked:$lock';
    final r = await _tryLogin(code, user, pass);
    if (r == 'bad_login') {
      await _loginFailed();
      final l = lockSecondsLeft();
      if (l > 0) return 'locked:$l';
    } else if (r == null) {
      await prefs.remove('fail_n');
      await prefs.remove('lock_until');
    }
    return r;
  }

  Future<String?> _tryLogin(String code, String user, String pass) async {
    try {
      return await _login(code, user, pass).timeout(const Duration(seconds: 40));
    } catch (_) {
      await cloud.clear();
      return 'net';
    }
  }

  Future<String?> _login(String code, String user, String pass) async {
    final e = await cloud.login(code, user, pass);
    if (e != null) return e;
    await prefs.remove('cache');
    me = null;
    business = null;
    customers = [];
    payments = [];
    readers = [];
    fuel = [];
    expenses = [];
    adminBiz = [];
    final err = await sync();
    if (me == null) {
      await cloud.clear();
      return err ?? 'net';
    }
    return null;
  }

  Future<void> logout() async {
    await Push.unregister(this);
    await cloud.clear();
    me = null;
    business = null;
    customers = [];
    readers = [];
    fuel = [];
    expenses = [];
    adminBiz = [];
    queue = [];
    photoQueue = [];
    await prefs.remove('cache');
    await prefs.remove('queue');
    await prefs.remove('photoq');
    notifyListeners();
  }

  // ---------- sync ----------
  Future<List> _all(String path) async {
    final out = [];
    for (var off = 0; off < 100000; off += 1000) {
      final r = await cloud.get('$path${path.contains('?') ? '&' : '?'}limit=1000&offset=$off');
      if (!r.ok) throw r.error;
      final l = r.body as List;
      out.addAll(l);
      if (l.length < 1000) break;
    }
    return out;
  }

  Future<String?> sync() async {
    if (syncing || !cloud.hasSession) return null;
    syncing = true;
    notifyListeners();
    try {
      if (queue.isNotEmpty || photoQueue.isNotEmpty) await _flush();
      final pr = await cloud.get('/rest/v1/profiles?select=*&id=eq.${cloud.uid}');
      if (pr.status == 0) {
        offline = true;
        return 'net';
      }
      if (!pr.ok || (pr.body as List).isEmpty) {
        if (pr.status == 401) await logout();
        return pr.ok ? 'no_profile' : pr.error;
      }
      me = Profile.fromJson((pr.body as List).first);
      offline = false;
      if (isAdmin) {
        final r = await cloud.rpc('admin_list_businesses', {});
        if (r.ok) {
          adminBiz = [for (final b in r.body as List) Business.fromJson(b)];
          final pl = await cloud.get('/rest/v1/businesses?select=id,plan,max_customers,trial_ends');
          if (pl.ok) {
            final m = {for (final x in pl.body as List) x['id']: x};
            for (final b in adminBiz) {
              final x = m[b.id];
              if (x == null) continue;
              b.plan = x['plan'] ?? 'standard';
              b.maxCustomers = x['max_customers'] as int?;
              b.trialEnds = x['trial_ends'] == null ? null : DateTime.parse('${x['trial_ends']}').toLocal();
            }
          }
        }
      } else {
        final br = await cloud.get('/rest/v1/businesses?select=*&id=eq.${me!.ownerId}');
        if (br.ok && (br.body as List).isNotEmpty) business = Business.fromJson((br.body as List).first);
        if (business != null && business!.usable) {
          final st = await cloud.get('/rest/v1/settings?select=*&owner_id=eq.${me!.ownerId}');
          if (st.ok && (st.body as List).isNotEmpty) settings = Settings.fromJson((st.body as List).first);
          boxes = [for (final c in await _all('/rest/v1/boxes?select=*&order=number.asc,id.asc')) BoxRec.fromJson(c)];
          customers = [for (final c in await _all('/rest/v1/customers?select=*&order=name.asc,id.asc')) Customer.fromJson(c)];
          final rs = [for (final r in await _all('/rest/v1/readings?select=*&order=taken_at.desc,id.asc')) ReadingRec.fromJson(r)];
          _attach(rs);
          readers = [for (final p in await _all('/rest/v1/profiles?select=*&role=eq.reader&order=username.asc,id.asc')) Profile.fromJson(p)];
          if (isOwner) {
            fuel = [for (final f in await _all('/rest/v1/fuel_purchases?select=*&order=bought_at.desc,id.asc')) FuelRec.fromJson(f)];
            expenses = [for (final f in await _all('/rest/v1/expenses?select=*&order=spent_at.desc,id.asc')) ExpenseRec.fromJson(f)];
          }
          if (isOwner) {
            payments = [for (final f in await _all('/rest/v1/payments?select=*&order=paid_at.desc,id.asc')) Payment.fromJson(f)];
            _attachPay();
            closings = [for (final f in await _all('/rest/v1/month_closings?select=*&order=month.desc,id.asc')) Closing.fromJson(f)];
          }
          _applyQueue();
        }
      }
      lastSync = DateTime.now();
      if (isOwner || isAdmin) Push.register(this);
      await _saveCache();
      return null;
    } catch (e) {
      offline = true;
      return e.toString();
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<void> _flush() async {
    final rest = <Map<String, dynamic>>[];
    for (final q in queue) {
      final rd = Map<String, dynamic>.from(q['reading']);
      final photo = q['photo'] as String?;
      if (photo != null && rd['photo_path'] != null) {
        if (!await _uploadPhoto(rd['photo_path'], photo)) {
          // keep the photo for a later retry, never block the reading itself
          photoQueue.add({'path': rd['photo_path'], 'file': photo});
        }
      }
      rd['owner_id'] = me?.ownerId;
      // ignore-duplicates: a re-sent reading (lost answer, restart) never makes a second bill or overwrites an owner's edit
      final r = await cloud.post('/rest/v1/readings?on_conflict=id', rd, ignore: true);
      // keep everything except a reading whose customer no longer exists (409): a bill is never thrown away
      if (!r.ok && r.status != 409) {
        rest.add(q);
      }
    }
    queue = rest;
    await _saveQueue();
    // retry photos that failed before
    final keep = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final p in photoQueue) {
      final path = p['path'] as String;
      if (!seen.add(path)) continue;
      final file = p['file'] as String;
      try {
        if (!await File(file).exists()) continue; // file gone, nothing to retry
      } catch (_) {
        continue;
      }
      if (!await _uploadPhoto(path, file)) keep.add(p);
    }
    photoQueue = keep;
    await prefs.setString('photoq', jsonEncode(photoQueue));
  }

  Future<bool> _uploadPhoto(String path, String file) async {
    try {
      final f = File(file);
      if (!await f.exists()) return true;
      return await cloud.upload(path, await f.readAsBytes());
    } catch (_) {
      return false;
    }
  }

  /// True when something is waiting to be sent: the auto-retry timer keeps running while this is true.
  bool get hasPendingWork => queue.isNotEmpty || photoQueue.isNotEmpty || offline;

  // ---------- readings ----------
  Future<String?> saveReading(Customer c, double value, {String? photoFile, List<Disc> discounts = const []}) async {
    final prev = c.flat ? c.lastValue : c.lastValue;
    final price = c.flat ? 0.0 : settings.price;
    final kwh = c.flat || (value - prev) < 0 ? 0.0 : value - prev;
    final amp = c.flat ? 0.0 : c.amps * settings.ampPrice;
    final sub = c.flat ? c.flatAmount : kwh * price + amp + settings.fee;
    final total = applyDiscounts(sub, discounts);
    final dnote = [for (final d in discounts) if (d.v > 0) d.label].join(' + ');
    final id = newId();
    final path = photoFile == null ? null : '${me!.ownerId}/${c.id}/$id.jpg';
    final rec = ReadingRec(
        id: id, customerId: c.id, readerId: me!.id, date: DateTime.now(), value: value,
        previous: prev, kwh: kwh, price: price, total: total, ampCharge: amp, discount: sub - total, discountNote: dnote, photoPath: path, pending: true,
        discounts: [for (final d in discounts) if (d.v > 0) {'p': d.pct, 'v': d.v}]);
    queue.add({'reading': rec.toJson(), 'photo': photoFile});
    await _saveQueue();
    c.readings.insert(0, rec);
    notifyListeners();
    await sync();
    return null;
  }

  // ---------- owner writes ----------
  Future<String?> _w(Resp r) async {
    if (r.ok) return null;
    if (r.status == 0) return 'net';
    return r.error;
  }

  Future<String?> upsertCustomer(Customer c, {bool isNew = false}) async {
    final body = {...c.toJson(), 'owner_id': me!.ownerId};
    final r = isNew ? await cloud.post('/rest/v1/customers', body) : await cloud.patch('/rest/v1/customers?id=eq.${c.id}', c.toJson()..remove('id'));
    final e = await _w(r);
    if (e == null) await sync();
    return e;
  }

  Future<String?> upsertBox(BoxRec b, {bool isNew = false}) async {
    final body = {...b.toJson(), 'owner_id': me!.ownerId};
    final r = isNew ? await cloud.post('/rest/v1/boxes', body) : await cloud.patch('/rest/v1/boxes?id=eq.${b.id}', b.toJson()..remove('id'));
    final e = await _w(r);
    if (e == null) await sync();
    return e;
  }

  Future<String?> deleteBox(BoxRec b) async {
    final e = await _w(await cloud.delete('/rest/v1/boxes?id=eq.${b.id}'));
    if (e == null) await sync();
    return e;
  }

  Future<String?> deleteCustomer(Customer c) async {
    final e = await _w(await cloud.delete('/rest/v1/customers?id=eq.${c.id}'));
    if (e == null) await sync();
    return e;
  }

  Future<String?> setBranding({String? name, String? logo, bool clearLogo = false}) async {
    if (!isOwner) return null;
    final e = await _w(await cloud.rpc('owner_set_branding', {'p_name': name, 'p_logo': logo, 'p_clear': clearLogo}));
    if (e == null && business != null) {
      final b = business!;
      if (name != null && name.trim().isNotEmpty) {
        business = Business(b.id, b.code, name.trim(), b.status, b.notes, b.expiresAt, b.createdAt)
          ..plan = b.plan..maxCustomers = b.maxCustomers..trialEnds = b.trialEnds..logo = b.logo;
      }
      if (clearLogo) { business!.logo = ''; } else if (logo != null) { business!.logo = logo; }
      await _saveCache();
      notifyListeners();
    }
    return e;
  }

  Future<String?> pushSettings() async {
    if (!isOwner) return null;
    final e = await _w(await cloud.patch('/rest/v1/settings?owner_id=eq.${me!.ownerId}', settings.toJson()));
    if (e == null) await _saveCache();
    notifyListeners();
    return e;
  }

  Future<String?> saveFuel(FuelRec f, {bool isNew = false}) async {
    final body = {...f.toJson(), 'owner_id': me!.ownerId, 'created_by': me!.id};
    final r = isNew ? await cloud.post('/rest/v1/fuel_purchases', body) : await cloud.patch('/rest/v1/fuel_purchases?id=eq.${f.id}', f.toJson()..remove('id'));
    final e = await _w(r);
    if (e == null) await sync();
    return e;
  }

  Future<String?> deleteFuel(FuelRec f) async {
    final e = await _w(await cloud.delete('/rest/v1/fuel_purchases?id=eq.${f.id}'));
    if (e == null) await sync();
    return e;
  }

  Future<String?> saveExpense(ExpenseRec f, {bool isNew = false}) async {
    final body = {...f.toJson(), 'owner_id': me!.ownerId, 'created_by': me!.id};
    final r = isNew ? await cloud.post('/rest/v1/expenses', body) : await cloud.patch('/rest/v1/expenses?id=eq.${f.id}', f.toJson()..remove('id'));
    final e = await _w(r);
    if (e == null) await sync();
    return e;
  }

  Future<String?> deleteExpense(ExpenseRec f) async {
    final e = await _w(await cloud.delete('/rest/v1/expenses?id=eq.${f.id}'));
    if (e == null) await sync();
    return e;
  }

  // ---------- team ----------
  Future<String?> createReader(String u, String p) async {
    final e = await _w(await cloud.rpc('create_reader', {'p_username': u, 'p_password': p}));
    if (e == null) await sync();
    return e;
  }

  Future<String?> resetPassword(String id, String p) async =>
      _w(await cloud.rpc('set_user_password', {'p_user': id, 'p_password': p}));

  String get webBase => prefs.getString('web_base') ?? '';
  Future<void> setWebBase(String v) async {
    var s = v.trim();
    if (s.isNotEmpty && !s.startsWith('http')) s = 'https://$s';
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    await prefs.setString('web_base', s);
  }

  /// Returns the private bill token for a customer (creates it once), or null on failure.
  Future<String?> customerLink(String customerId) async {
    final r = await cloud.rpc('create_customer_link', {'p_customer': customerId});
    return r.ok && r.body is String ? r.body as String : null;
  }

  Future<bool> revokeLink(String customerId) async => (await cloud.rpc('revoke_customer_link', {'p_customer': customerId})).ok;

  Future<String?> deleteReader(String id) async {
    final e = await _w(await cloud.rpc('delete_reader', {'p_user': id}));
    if (e == null) await sync();
    return e;
  }

  // ---------- admin ----------
  Future<String?> adminCreate(String name, String user, String pass, int days, double? amount) async {
    final r = await cloud.rpc('admin_create_business',
        {'p_name': name, 'p_username': user, 'p_password': pass, 'p_days': days, 'p_amount': amount});
    final e = await _w(r);
    if (e == null) await sync();
    return e;
  }

  Future<String?> adminRenew(String id, int days, double? amount, String note, {String method = 'cash', String currency = 'USD'}) async {
    final e = await _w(await cloud.rpc('admin_renew', {'p_business': id, 'p_days': days, 'p_amount': amount, 'p_note': note, 'p_method': method, 'p_currency': currency}));
    if (e == null) await sync();
    return e;
  }

  Future<String?> adminSetContact(String id, String phone, int grace) async {
    final e = await _w(await cloud.rpc('admin_set_contact', {'p_business': id, 'p_phone': phone, 'p_grace': grace}));
    if (e == null) await sync();
    return e;
  }

  Future<List<Renewal>> adminAllRenewals() async {
    final r = await cloud.get('/rest/v1/business_renewals?select=*&order=created_at.desc&limit=2000');
    return r.ok ? [for (final x in r.body as List) Renewal.fromJson(x)] : [];
  }

  Future<String?> adminSetPlan(String id, String plan, int max, int trialDays) async {
    final e = await _w(await cloud.rpc('admin_set_plan', {'p_business': id, 'p_plan': plan, 'p_max': max, 'p_trial_days': trialDays}));
    if (e == null) await sync();
    return e;
  }

  Future<String?> adminStatus(String id, String status) async {
    final e = await _w(await cloud.rpc('admin_set_status', {'p_business': id, 'p_status': status}));
    if (e == null) await sync();
    return e;
  }

  Future<String?> adminUpdate(String id, String name, String notes, DateTime? exp) async {
    final e = await _w(await cloud.rpc('admin_update_business',
        {'p_business': id, 'p_name': name, 'p_notes': notes, 'p_expires': exp?.toUtc().toIso8601String()}));
    if (e == null) await sync();
    return e;
  }

  Future<String?> adminResetPassword(String id, String pass) async =>
      _w(await cloud.rpc('admin_reset_owner_password', {'p_business': id, 'p_password': pass}));

  Future<List<Renewal>> adminRenewals(String id) async {
    final r = await cloud.get('/rest/v1/business_renewals?select=*&business_id=eq.$id&order=created_at.desc');
    return r.ok ? [for (final x in r.body as List) Renewal.fromJson(x)] : [];
  }
}
