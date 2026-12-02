import 'dart:math';

String newId() {
  final r = Random.secure();
  String h(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
  return '${h(8)}-${h(4)}-4${h(3)}-${'89ab'[r.nextInt(4)]}${h(3)}-${h(12)}';
}

double _d(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse('$v') ?? 0);
DateTime _t(dynamic v) => v == null ? DateTime.now() : DateTime.parse('$v').toLocal();
String ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Profile {
  final String id, username, role, ownerId;
  Profile(this.id, this.username, this.role, this.ownerId);
  factory Profile.fromJson(Map j) => Profile(j['id'], j['username'] ?? '', j['role'] ?? 'reader', j['owner_id'] ?? j['id']);
  Map<String, dynamic> toJson() => {'id': id, 'username': username, 'role': role, 'owner_id': ownerId};
}

class Business {
  final String id, code, name, status, notes;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  // admin list extras
  final String ownerUsername;
  final int customers, readers, readings30d;
  final double paidTotal;
  final DateTime? lastReading;
  String plan = 'standard';
  String logo = '';
  int graceDays = 0;
  String phone = '';
  int? maxCustomers;
  DateTime? trialEnds;
  Business(this.id, this.code, this.name, this.status, this.notes, this.expiresAt, this.createdAt,
      {this.ownerUsername = '', this.customers = 0, this.readers = 0, this.readings30d = 0, this.paidTotal = 0, this.lastReading});
  factory Business.fromJson(Map j) => Business(
      j['id'], j['code'] ?? '', j['name'] ?? '', j['status'] ?? 'active', j['notes'] ?? '',
      j['expires_at'] == null ? null : _t(j['expires_at']),
      j['created_at'] == null ? null : _t(j['created_at']),
      ownerUsername: j['owner_username'] ?? '',
      customers: (j['customers'] ?? 0) as int,
      readers: (j['readers'] ?? 0) as int,
      readings30d: (j['readings_30d'] ?? 0) as int,
      paidTotal: _d(j['paid_total']),
      lastReading: j['last_reading'] == null ? null : _t(j['last_reading']))
    ..logo = (j['logo'] ?? '') as String
    ..graceDays = (j['grace_days'] ?? 0) as int
    ..phone = (j['phone'] ?? '') as String
    ..plan = j['plan'] ?? 'standard'
    ..maxCustomers = j['max_customers'] as int?
    ..trialEnds = j['trial_ends'] == null ? null : _t(j['trial_ends']);
  Map<String, dynamic> toJson() => {
        'id': id, 'code': code, 'name': name, 'status': status, 'notes': notes,
        'expires_at': expiresAt?.toUtc().toIso8601String(),
        'created_at': createdAt?.toUtc().toIso8601String(),
        'logo': logo, 'grace_days': graceDays, 'phone': phone, 'plan': plan, 'max_customers': maxCustomers, 'trial_ends': trialEnds?.toUtc().toIso8601String(),
      };
  /// Past the expiry date AND past the grace days (same rule as the server).
  bool get expired => expiresAt != null && expiresAt!.add(Duration(days: graceDays)).isBefore(DateTime.now());
  /// Expiry date passed but still inside the grace days.
  bool get inGrace => expiresAt != null && expiresAt!.isBefore(DateTime.now()) && !expired;
  bool get usable => status == 'active' && !expired;
  int? get daysLeft => expiresAt?.difference(DateTime.now()).inDays;
}

class Settings {
  double price, fee;
  bool usd;
  int decimals;
  String billLang;
  String? tplAr, tplEn;
  double lbpRate, ampPrice, tankOpening, kwhPerLiter, tankAlert;
  bool showBoth;
  String? invoicePhone, invoiceNote;
  Settings({this.price = 0.35, this.fee = 0, this.usd = true, this.decimals = 0, this.billLang = 'ar', this.tplAr, this.tplEn,
      this.lbpRate = 90000, this.ampPrice = 0, this.showBoth = false, this.tankOpening = 0, this.kwhPerLiter = 3, this.tankAlert = 200});
  factory Settings.fromJson(Map j) => Settings(
      price: _d(j['price']), fee: _d(j['fee']), usd: j['usd'] ?? true,
      decimals: (j['decimals'] ?? 0) as int, billLang: j['bill_lang'] ?? 'ar',
      tplAr: j['tpl_ar'], tplEn: j['tpl_en'],
      lbpRate: j['lbp_rate'] == null ? 90000 : _d(j['lbp_rate']), ampPrice: _d(j['amp_price']), showBoth: j['show_both'] ?? false,
      tankOpening: _d(j['tank_opening']), kwhPerLiter: j['kwh_per_liter'] == null ? 3 : _d(j['kwh_per_liter']), tankAlert: j['tank_alert'] == null ? 200 : _d(j['tank_alert']))
    ..invoicePhone = j['invoice_phone']
    ..invoiceNote = j['invoice_note'];
  Map<String, dynamic> toJson() => {
        'price': price, 'fee': fee, 'usd': usd, 'decimals': decimals,
        'bill_lang': billLang, 'tpl_ar': tplAr, 'tpl_en': tplEn,
        'lbp_rate': lbpRate, 'amp_price': ampPrice, 'show_both': showBoth,
        'tank_opening': tankOpening, 'kwh_per_liter': kwhPerLiter, 'tank_alert': tankAlert, 'invoice_phone': invoicePhone, 'invoice_note': invoiceNote,
      };
}

class ReadingRec {
  final String id;
  final String customerId;
  final String? readerId;
  final DateTime date;
  final double value, previous, kwh, price, total, ampCharge, discount;
  final String discountNote;
  final String? photoPath;
  bool pending;
  final List<Map<String, dynamic>> discounts; // [{p: percent?, v: value}] as applied, so a recalculation is exact
  final bool adjusted; // previous value was corrected by the server (two readers, same customer)
  ReadingRec({required this.id, required this.customerId, this.readerId, required this.date, required this.value,
      required this.previous, required this.kwh, required this.price, required this.total, this.ampCharge = 0, this.discount = 0, this.discountNote = '', this.photoPath, this.pending = false, this.adjusted = false, this.discounts = const []});
  factory ReadingRec.fromJson(Map j) => ReadingRec(
      id: j['id'], customerId: j['customer_id'], readerId: j['reader_id'], date: _t(j['taken_at']),
      value: _d(j['value']), previous: _d(j['previous']), kwh: _d(j['kwh']), price: _d(j['price']),
      total: _d(j['total']), ampCharge: _d(j['amp_charge']), discount: _d(j['discount']), discountNote: j['discount_note'] ?? '', photoPath: j['photo_path'], adjusted: j['adjusted'] == true,
      discounts: j['discounts'] is List ? [for (final d in j['discounts']) Map<String, dynamic>.from(d as Map)] : const []);
  Map<String, dynamic> toJson() => {
        'id': id, 'customer_id': customerId, 'reader_id': readerId,
        'taken_at': date.toUtc().toIso8601String(), 'value': value, 'previous': previous,
        'kwh': kwh, 'price': price, 'total': total, 'amp_charge': ampCharge, 'discount': discount, 'discount_note': discountNote, 'photo_path': photoPath, 'adjusted': adjusted, 'discounts': discounts.isEmpty ? null : discounts,
      };
}

class Customer {
  final String id;
  String name, meterNo, phone;
  double startReading, amps, openingBalance;
  String? assignedTo, boxId;
  String subType = 'metered'; // metered | flat
  double flatAmount = 0;
  bool get flat => subType == 'flat';
  List<ReadingRec> readings = [];
  List<Payment> payments = [];
  Customer({required this.id, required this.name, this.meterNo = '', this.phone = '', this.startReading = 0, this.assignedTo, this.amps = 0, this.openingBalance = 0});
  factory Customer.fromJson(Map j) => Customer(
      id: j['id'], name: j['name'] ?? '', meterNo: j['meter_no'] ?? '', phone: j['phone'] ?? '',
      startReading: _d(j['start_reading']), assignedTo: j['assigned_to'], amps: _d(j['amps']), openingBalance: _d(j['opening_balance']))
    ..boxId = j['box_id']
    ..subType = j['sub_type'] ?? 'metered'
    ..flatAmount = _d(j['flat_amount']);
  Map<String, dynamic> toJson() => {
        'box_id': boxId, 'sub_type': subType, 'flat_amount': flatAmount,
        'id': id, 'name': name, 'meter_no': meterNo, 'phone': phone,
        'start_reading': startReading, 'assigned_to': assignedTo, 'amps': amps, 'opening_balance': openingBalance,
      };
  ReadingRec? get last => readings.isEmpty ? null : readings.first; // sorted newest first
  double get lastValue => last?.value ?? startReading;
  double get billed => readings.fold(0.0, (a, r) => a + r.total);
  double get paid => payments.fold(0.0, (a, p) => a + p.base);
  /// Amount the customer still owes, in the business base currency.
  double get balance => openingBalance + billed - paid;
}

class Payment {
  final String id;
  final String customerId;
  final double amount, rate, base;
  final String currency, note;
  final DateTime date;
  Payment({required this.id, required this.customerId, required this.amount, this.currency = 'USD', this.rate = 1, required this.base, required this.date, this.note = ''});
  factory Payment.fromJson(Map j) => Payment(
      id: j['id'], customerId: j['customer_id'], amount: _d(j['amount']), currency: j['currency'] ?? 'USD',
      rate: _d(j['rate']), base: _d(j['base_amount']), date: _t(j['paid_at']), note: j['note'] ?? '');
  Map<String, dynamic> toJson() => {
        'id': id, 'customer_id': customerId, 'amount': amount, 'currency': currency, 'rate': rate,
        'base_amount': base, 'paid_at': date.toUtc().toIso8601String(), 'note': note,
      };
}

class FuelRec {
  final String id;
  DateTime date;
  double liters, pricePerLiter;
  String supplier, note;
  FuelRec({required this.id, required this.date, required this.liters, required this.pricePerLiter, this.supplier = '', this.note = ''});
  double get cost => liters * pricePerLiter;
  factory FuelRec.fromJson(Map j) => FuelRec(
      id: j['id'], date: DateTime.parse(j['bought_at']), liters: _d(j['liters']),
      pricePerLiter: _d(j['price_per_liter']), supplier: j['supplier'] ?? '', note: j['note'] ?? '');
  Map<String, dynamic> toJson() => {
        'id': id, 'bought_at': ymd(date), 'liters': liters, 'price_per_liter': pricePerLiter,
        'supplier': supplier, 'note': note,
      };
}

class ExpenseRec {
  final String id;
  DateTime date;
  String category, note;
  double amount;
  ExpenseRec({required this.id, required this.date, required this.category, required this.amount, this.note = ''});
  factory ExpenseRec.fromJson(Map j) => ExpenseRec(
      id: j['id'], date: DateTime.parse(j['spent_at']), category: j['category'] ?? 'other',
      amount: _d(j['amount']), note: j['note'] ?? '');
  Map<String, dynamic> toJson() => {
        'id': id, 'spent_at': ymd(date), 'category': category, 'amount': amount, 'note': note,
      };
}

class Renewal {
  final int days;
  final double? amount;
  final String note;
  final DateTime at;
  final String method, currency, businessId;
  Renewal(this.days, this.amount, this.note, this.at, {this.method = 'cash', this.currency = 'USD', this.businessId = ''});
  factory Renewal.fromJson(Map j) => Renewal(j['days'], j['amount'] == null ? null : _d(j['amount']), j['note'] ?? '', _t(j['created_at']),
      method: j['method'] ?? 'cash', currency: j['currency'] ?? 'USD', businessId: j['business_id'] ?? '');
}

class Closing {
  final String month;
  final Map<String, dynamic> summary;
  final DateTime at;
  Closing(this.month, this.summary, this.at);
  factory Closing.fromJson(Map j) => Closing(j['month'], Map<String, dynamic>.from(j['summary'] ?? {}), _t(j['closed_at']));
  Map<String, dynamic> toJson() => {'month': month, 'summary': summary, 'closed_at': at.toUtc().toIso8601String()};
}

class BoxRec {
  final String id;
  String number, area, details;
  BoxRec({required this.id, required this.number, this.area = '', this.details = ''});
  factory BoxRec.fromJson(Map j) => BoxRec(id: j['id'], number: j['number'] ?? '', area: j['area'] ?? '', details: j['details'] ?? '');
  Map<String, dynamic> toJson() => {'id': id, 'number': number, 'area': area, 'details': details};
}
