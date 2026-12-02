import '../alerts/alerts.dart';
import '../security/pin.dart';
import 'template.dart';

/// One rating band: from [minPercent] up, the evaluation reads [label].
class RatingBand {
  const RatingBand({required this.minPercent, required this.label});

  final num minPercent;
  final String label;

  Map<String, dynamic> toJson() => {'minPercent': minPercent, 'label': label};

  factory RatingBand.fromJson(Map<String, dynamic> j) =>
      RatingBand(minPercent: (j['minPercent'] as num?) ?? 0, label: '${j['label'] ?? ''}');
}

/// Everything the app can be re-configured with. The template, the rating bands
/// and the reopen guard all live here, so none of them is a constant in code.
class AppSettings {
  AppSettings({
    required this.template,
    required this.ratings,
    this.allowReopen = false,
    this.reopenPinHash = '',
    this.managerName = '',
    this.alertRules = const AlertRules(),
    this.lang = 'ar',
    PinSlot? managerPin,
  }) : managerPin = managerPin ?? PinSlot();

  ScoreTemplate template;
  List<RatingBand> ratings;

  /// Whether a signed evaluation may be reopened at all. Off by default.
  bool allowReopen;

  /// SHA-256 of the reopen PIN. Empty means no PIN was set, so reopening is refused.
  String reopenPinHash;
  String managerName;
  AlertRules alertRules;

  /// The screen language, 'ar' or 'en'. Kept with the data so it survives a restart.
  String lang;

  /// The manager's PIN. Never written to an export file.
  PinSlot managerPin;

  AppSettings copy() => AppSettings(
        template: template,
        ratings: List<RatingBand>.from(ratings),
        allowReopen: allowReopen,
        reopenPinHash: reopenPinHash,
        managerName: managerName,
        alertRules: alertRules,
        lang: lang,
        managerPin: managerPin,
      );

  Map<String, dynamic> toJson({bool withPin = true}) => {
        'template': template.toJson(),
        'ratings': [for (final r in ratings) r.toJson()],
        'allowReopen': allowReopen,
        'reopenPinHash': reopenPinHash,
        'managerName': managerName,
        'alertRules': alertRules.toJson(),
        'lang': lang,
        if (withPin) 'managerPin': managerPin.toJson(),
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        template: j['template'] is Map
            ? ScoreTemplate.fromJson((j['template'] as Map).cast<String, dynamic>())
            : ScoreTemplate.standard(),
        ratings: (j['ratings'] as List? ?? const []).isEmpty
            ? standardRatings()
            : [for (final r in (j['ratings'] as List)) RatingBand.fromJson((r as Map).cast<String, dynamic>())],
        allowReopen: j['allowReopen'] == true,
        reopenPinHash: '${j['reopenPinHash'] ?? ''}',
        managerName: '${j['managerName'] ?? ''}',
        managerPin: PinSlot.fromJson(j['managerPin']),
        lang: j['lang'] == 'en' ? 'en' : 'ar',
        alertRules: AlertRules.fromJson(j['alertRules'] is Map ? (j['alertRules'] as Map).cast<String, dynamic>() : null),
      );

  /// 95-100 ممتاز، 85-94 جيد، 75-84 متوسط، أقل من 75 ضعيف.
  static List<RatingBand> standardRatings() => const [
        RatingBand(minPercent: 95, label: 'ممتاز'),
        RatingBand(minPercent: 85, label: 'جيد'),
        RatingBand(minPercent: 75, label: 'متوسط'),
        RatingBand(minPercent: 0, label: 'ضعيف'),
      ];

  static AppSettings defaults() => AppSettings(template: ScoreTemplate.standard(), ratings: standardRatings());
}
