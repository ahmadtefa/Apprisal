/// The three work sheets a rep keeps, in data: the visit plan and daily report,
/// the coverage list and the sales funnel. Every record has a stable id made on
/// the device that created it and an updated time, so a file sent by a rep can be
/// merged into the manager's data without duplicating anything.
library;

DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse('$v');
String _s(Object? v) => v == null ? '' : '$v';

/// A hospital, center or clinic: the thing every sheet is about.
class Account {
  Account({
    required this.id,
    required this.name,
    this.type = '',
    this.area = '',
    this.marketClass = '',
    this.customerClass = '',
    this.repId = '',
    this.deleted = false,
    required this.updatedAt,
  });

  final String id;
  String name;
  String type;
  String area;

  /// A, B or C by size (the kPIs sheet), or empty.
  String marketClass;

  /// A, B or C by what the account bought from us, or empty.
  String customerClass;

  /// The rep this account belongs to, or empty when it is shared.
  String repId;
  bool deleted;
  DateTime updatedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'area': area,
        'marketClass': marketClass,
        'customerClass': customerClass,
        'repId': repId,
        'deleted': deleted,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: _s(j['id']),
        name: _s(j['name']),
        type: _s(j['type']),
        area: _s(j['area']),
        marketClass: _s(j['marketClass']),
        customerClass: _s(j['customerClass']),
        repId: _s(j['repId']),
        deleted: j['deleted'] == true,
        updatedAt: _date(j['updatedAt']) ?? DateTime.now(),
      );
}

/// One visit: planned before, reported after (the Report and plan sheet).
class Visit {
  Visit({
    required this.id,
    required this.repId,
    required this.date,
    this.accountId = '',
    this.customer = '',
    this.speciality = '',
    this.timePlanned = '',
    this.productPlanned = '',
    this.objective = '',
    this.done,
    this.notDoneReason = '',
    this.productDiscussed = '',
    this.agreed = '',
    this.nextVisitDate,
    this.nextVisitNote = '',
    this.deleted = false,
    required this.updatedAt,
  });

  final String id;
  final String repId;
  DateTime date;
  String accountId;
  String customer;
  String speciality;

  /// AM or PM, or empty.
  String timePlanned;
  String productPlanned;
  String objective;

  /// null = not reported yet, true = YES, false = NO.
  bool? done;
  String notDoneReason;
  String productDiscussed;
  String agreed;
  DateTime? nextVisitDate;
  String nextVisitNote;
  bool deleted;
  DateTime updatedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'repId': repId,
        'date': date.toIso8601String(),
        'accountId': accountId,
        'customer': customer,
        'speciality': speciality,
        'timePlanned': timePlanned,
        'productPlanned': productPlanned,
        'objective': objective,
        'done': done,
        'notDoneReason': notDoneReason,
        'productDiscussed': productDiscussed,
        'agreed': agreed,
        'nextVisitDate': nextVisitDate?.toIso8601String(),
        'nextVisitNote': nextVisitNote,
        'deleted': deleted,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Visit.fromJson(Map<String, dynamic> j) => Visit(
        id: _s(j['id']),
        repId: _s(j['repId']),
        date: _date(j['date']) ?? DateTime.now(),
        accountId: _s(j['accountId']),
        customer: _s(j['customer']),
        speciality: _s(j['speciality']),
        timePlanned: _s(j['timePlanned']),
        productPlanned: _s(j['productPlanned']),
        objective: _s(j['objective']),
        done: j['done'] is bool ? j['done'] as bool : null,
        notDoneReason: _s(j['notDoneReason']),
        productDiscussed: _s(j['productDiscussed']),
        agreed: _s(j['agreed']),
        nextVisitDate: _date(j['nextVisitDate']),
        nextVisitNote: _s(j['nextVisitNote']),
        deleted: j['deleted'] == true,
        updatedAt: _date(j['updatedAt']) ?? DateTime.now(),
      );
}

/// A sales opportunity (a row of the Sales Funnel sheet).
class Opportunity {
  Opportunity({
    required this.id,
    required this.repId,
    this.accountId = '',
    this.customer = '',
    this.speciality = '',
    this.mobile = '',
    this.items = '',
    this.offer = false,
    this.offerDate,
    this.status = '',
    this.expectedAmount = 0,
    this.expectedMonth = 0,
    this.actualAmount = 0,
    this.actualDate,
    this.deleted = false,
    required this.updatedAt,
  });

  final String id;
  final String repId;
  String accountId;
  String customer;
  String speciality;
  String mobile;
  String items;
  bool offer;
  DateTime? offerDate;

  /// The sheet's "current situation", free text.
  String status;
  num expectedAmount;

  /// 1 to 12, the month the amount is expected to close, or 0 when not set.
  int expectedMonth;
  num actualAmount;
  DateTime? actualDate;
  bool deleted;
  DateTime updatedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'repId': repId,
        'accountId': accountId,
        'customer': customer,
        'speciality': speciality,
        'mobile': mobile,
        'items': items,
        'offer': offer,
        'offerDate': offerDate?.toIso8601String(),
        'status': status,
        'expectedAmount': expectedAmount,
        'expectedMonth': expectedMonth,
        'actualAmount': actualAmount,
        'actualDate': actualDate?.toIso8601String(),
        'deleted': deleted,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Opportunity.fromJson(Map<String, dynamic> j) => Opportunity(
        id: _s(j['id']),
        repId: _s(j['repId']),
        accountId: _s(j['accountId']),
        customer: _s(j['customer']),
        speciality: _s(j['speciality']),
        mobile: _s(j['mobile']),
        items: _s(j['items']),
        offer: j['offer'] == true,
        offerDate: _date(j['offerDate']),
        status: _s(j['status']),
        expectedAmount: (j['expectedAmount'] as num?) ?? 0,
        expectedMonth: (j['expectedMonth'] as num?)?.toInt() ?? 0,
        actualAmount: (j['actualAmount'] as num?) ?? 0,
        actualDate: _date(j['actualDate']),
        deleted: j['deleted'] == true,
        updatedAt: _date(j['updatedAt']) ?? DateTime.now(),
      );
}

/// The planned number of visits per month for one account in one year
/// (a row of the Coverage List sheet). The total is always computed.
class CoverageRow {
  CoverageRow({
    required this.id,
    required this.repId,
    required this.year,
    required this.accountId,
    List<int>? months,
    this.deleted = false,
    required this.updatedAt,
  }) : months = months ?? List<int>.filled(12, 0);

  final String id;
  final String repId;
  final int year;
  final String accountId;

  /// Twelve counts, January first.
  final List<int> months;
  bool deleted;
  DateTime updatedAt;

  int get total => months.fold(0, (a, b) => a + b);

  Map<String, dynamic> toJson() => {
        'id': id,
        'repId': repId,
        'year': year,
        'accountId': accountId,
        'months': months,
        'deleted': deleted,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory CoverageRow.fromJson(Map<String, dynamic> j) {
    final raw = (j['months'] as List?) ?? const [];
    final months = List<int>.filled(12, 0);
    for (var i = 0; i < 12 && i < raw.length; i++) {
      months[i] = (raw[i] as num?)?.toInt() ?? 0;
    }
    return CoverageRow(
      id: _s(j['id']),
      repId: _s(j['repId']),
      year: (j['year'] as num?)?.toInt() ?? DateTime.now().year,
      accountId: _s(j['accountId']),
      months: months,
      deleted: j['deleted'] == true,
      updatedAt: _date(j['updatedAt']) ?? DateTime.now(),
    );
  }
}

/// The drop-down lists. The manager edits them; a rep picks from them.
class Lookups {
  Lookups({
    List<String>? specialities,
    List<String>? objectives,
    List<String>? accountTypes,
    List<String>? areas,
    List<String>? products,
  })  : specialities = specialities ?? List<String>.of(_defaultSpecialities),
        objectives = objectives ?? List<String>.of(_defaultObjectives),
        accountTypes = accountTypes ?? List<String>.of(_defaultAccountTypes),
        areas = areas ?? <String>[],
        products = products ?? <String>[];

  final List<String> specialities;
  final List<String> objectives;
  final List<String> accountTypes;
  final List<String> areas;
  final List<String> products;

  static const List<String> _defaultSpecialities = [
    'Oncology', 'General Surgery', 'Gyna', 'ENT', 'Purchases', 'Bio-Engineering Administration', 'Nursing',
    'Warehouse Officer', 'Bariatric Surgery', 'Urology', 'Cardiology', 'Ortho', 'GIT', 'ICU', 'Anesthesia',
  ];

  static const List<String> _defaultObjectives = [
    'حضور عمليه', 'عمل ديمو', 'تدريب للعميل', 'ورشه عمل', 'Group presentation', 'متابعه مناقصه', 'استكشاف',
    'شرح للمواصفات', 'حضور جلسه', 'متابعه العرض الفني', 'حضور فتح مالي', 'متابعه العرض المالي', 'توصيل بضاعه',
    'تحصيل', 'تبديل بضاعه', 'تقويه للعلاقه مع العميل', 'حضور مؤتمر', 'تحضير للمؤتمر', 'فحص جهاز', 'متابعه لفاتورة',
    'تسليم جهاز ديمو', 'مناقشه دراسه علميه', 'متابعه اصدار امر توريد', 'استلام امر توريد', 'حل مشكله',
    'مكتب اعمال اداريه', 'Survey', 'other', 'معاينه لموقع قبل التوريد', 'معاينه مع العميل بمعرض الشركه',
  ];

  static const List<String> _defaultAccountTypes = [
    'مستشفي جامعي', 'مستشفي وزارة الصحه', 'مستشفي خاص', 'جمعيه شرعيه', 'متبرع', 'شركات خاصه', 'مستشفي لجان تحفظ',
  ];

  Map<String, dynamic> toJson() => {
        'specialities': specialities,
        'objectives': objectives,
        'accountTypes': accountTypes,
        'areas': areas,
        'products': products,
      };

  factory Lookups.fromJson(Map<String, dynamic> j) {
    List<String>? list(String k) => j[k] is List ? [for (final v in j[k] as List) '$v'] : null;
    return Lookups(
      specialities: list('specialities'),
      objectives: list('objectives'),
      accountTypes: list('accountTypes'),
      areas: list('areas'),
      products: list('products'),
    );
  }
}

/// All three sheets' data for every rep on this device.
class SheetsData {
  SheetsData({
    List<Account>? accounts,
    List<Visit>? visits,
    List<Opportunity>? opportunities,
    List<CoverageRow>? coverage,
    Lookups? lookups,
    List<Map<String, dynamic>>? imports,
    Map<String, int>? exportSeq,
  })  : imports = imports ?? <Map<String, dynamic>>[],
        exportSeq = exportSeq ?? <String, int>{},
        accounts = accounts ?? <Account>[],
        visits = visits ?? <Visit>[],
        opportunities = opportunities ?? <Opportunity>[],
        coverage = coverage ?? <CoverageRow>[],
        lookups = lookups ?? Lookups();

  final List<Account> accounts;
  final List<Visit> visits;
  final List<Opportunity> opportunities;
  final List<CoverageRow> coverage;
  final Lookups lookups;

  /// One entry per file imported from a rep: rep, file number, checksum, counts and time.
  final List<Map<String, dynamic>> imports;

  /// The last exchange-file number this device wrote, per rep id.
  final Map<String, int> exportSeq;

  Account? account(String id) {
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  String accountName(String id) => account(id)?.name ?? '';

  Map<String, dynamic> toJson() => {
        'accounts': [for (final a in accounts) a.toJson()],
        'visits': [for (final v in visits) v.toJson()],
        'opportunities': [for (final o in opportunities) o.toJson()],
        'coverage': [for (final c in coverage) c.toJson()],
        'lookups': lookups.toJson(),
        'imports': imports,
        'exportSeq': exportSeq,
      };

  factory SheetsData.fromJson(Map<String, dynamic> j) {
    List<T> read<T>(String k, T Function(Map<String, dynamic>) f) =>
        [for (final e in (j[k] as List? ?? const [])) f((e as Map).cast<String, dynamic>())];
    return SheetsData(
      accounts: read('accounts', Account.fromJson),
      visits: read('visits', Visit.fromJson),
      opportunities: read('opportunities', Opportunity.fromJson),
      coverage: read('coverage', CoverageRow.fromJson),
      lookups: j['lookups'] is Map ? Lookups.fromJson((j['lookups'] as Map).cast<String, dynamic>()) : null,
      imports: [for (final e in (j['imports'] as List? ?? const [])) (e as Map).cast<String, dynamic>()],
      exportSeq: {for (final e in ((j['exportSeq'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()},
    );
  }
}
