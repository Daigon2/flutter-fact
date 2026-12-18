/// Was ein Tipp auf einen Fakt-Ballon auslöst: sammeln oder nur die
/// Mini-Vorschau.
///
/// ## Die Regel, und warum sie hart erkämpft ist
///
/// `screen-map.jsx:2129-2145`. Innerhalb des Sammelradius wird gesammelt,
/// **alles andere zeigt nur den Mini-Teaser, und „alles andere" schließt
/// „keine Ortung" ausdrücklich ein**. Der Kommentar an der Fundstelle nennt
/// den Fehler, der dazu geführt hat, im Wortlaut: „ohne GPS NIE die
/// Fakt-Detail-Seite direkt oeffnen. Sonst koennte man durch Antippen aus
/// 1000 km Entfernung einen Fakt ‚lesen'". Vorher stand dort ein
/// `!dist || dist <= 50`, und der `!dist`-Zweig hat genau dieses Loch
/// geöffnet: ein Nutzer in Italien bekam einen Münchner Fakt vollständig
/// angezeigt.
///
/// Das ist keine Feinheit am Rand, sondern die Vor-Ort-Mechanik der ganzen
/// App. Wer diese Bedingung beim Aufräumen entfernt, weil sie wie eine
/// überflüssige Null-Prüfung aussieht, macht die App vom Sofa aus
/// durchlesbar. Dieselbe Begründung steht ein zweites Mal an `FactRoute` in
/// `lib/app/routing/app_routes.dart`, und zwar mit Absicht: die Route ist die
/// andere Stelle, an der man sie brechen könnte.
///
/// ## Der Vergleich ist `<` und nicht `<=`
///
/// Die Quelle widerspricht sich an derselben Zahl, gemessen am 02.09.2026 und
/// als E-67 aufgenommen: `dist < COIN_RADIUS` bei der Münz-Animation
/// (`:2249`, die Konstante heißt dort „in-range threshold"), `distM < 150` am
/// Nächster-Fakt-Knopf (`:3775`, `:3781`), aber `dist <= 150` beim Tipp auf
/// einen Ballon (`:2131`). Zwei von drei Fundstellen und der Name der
/// Konstante sagen „ausschließend", und
/// `factProximityRadiusInMeters` hält seit Schritt 17 fest, dass 150 Meter
/// **außen** liegen. Ein eigener Radius für den Tipp wäre eine vierte
/// Wahrheit.
///
/// **Der Unterschied trifft nur den Fall „genau 150,0 Meter"** und ist
/// deshalb praktisch nie zu sehen. Er steht hier trotzdem, weil er sonst beim
/// nächsten Lesen wie Schlamperei aussieht und jemand ihn „korrigiert".
///
/// ## Was hier bewusst fehlt
///
/// **Der Tour-Zweig.** Vor der Entfernungsprüfung fragt die Quelle
/// (`:2120-2127`), ob der Fakt ein noch nicht gesammelter Stopp der laufenden
/// Tour ist, und zeigt dann statt allem anderen die Hinweis-Tafel. Das gehört
/// zu Phase 6 (`features/tours`), hat heute keinen Zustand, an dem es hängen
/// könnte, und wäre hier Vorrat (ADR-002). Kommt er, ist er ein dritter
/// [FactTapAction] und keine Änderung an dieser Regel.
///
/// **Der gesammelte Zustand.** Ein bereits gesammelter Fakt bekommt in der
/// Quelle dasselbe Verhalten wie jeder andere; nur die Tour-Abfrage darüber
/// liest ihn.
///
/// Seit dem 02.09.2026 gibt es im Neubau eine Quelle dafür
/// (`CollectedFactsStore`), und diese Regel liest sie trotzdem nicht. **Das
/// ist die Parität, und sie ist hier auch die richtige Wahl**, weil ein
/// gesammelter Fakt ansonsten unlesbar würde: der Tipp ist der einzige Weg in
/// die Akte. Was in der Quelle daran hängt, ist dagegen ein Defekt und wird
/// nicht nachgebaut: sie bucht bei **jedem** Tipp 50 Münzen, auch beim
/// zwanzigsten auf denselben Fakt (E-69). Der Neubau bucht im Client
/// überhaupt nicht.
///
/// Die Stelle, die den Sammelzustand jetzt liest, ist
/// `fact_auto_collect.dart`: dort ist er der Unterschied zwischen „springt
/// von selbst auf" und „springt immer wieder auf".
///
/// ## Warum die Regel in `discovery` liegt und nicht in `collection`
///
/// `lib/features/README.md` weist `discovery` ausdrücklich **nicht** die
/// „Sammel-Regeln" zu, und `collection` besitzt die „Sammel-Berechtigung".
/// Nach dem Buchstaben gehörte diese Datei also dorthin. Sie liegt trotzdem
/// hier, aus zwei nachprüfbaren Gründen:
///
/// 1. **Sie beantwortet keine Berechtigungsfrage, sondern eine
///    Interaktionsfrage:** was tut ein Tipp auf die Karte. Ob ein Sammeln
///    wirklich gutgeschrieben wird, entscheidet der Server
///    (`docs/engineering/security.md`), und das ist der Teil, der
///    `collection` gehört und den es noch nicht gibt.
/// 2. **Der Nähe-Radius gehört `discovery`.** Er steht seit P17 in
///    `domain/fact_proximity_rules.dart`. Eine Kopie der Zahl in
///    `collection` wäre die vierte Wahrheit, die E-67 gerade beseitigt hat.
///
/// Sobald `features/collection` mit einem Server-Vertrag entsteht, ist der
/// richtige Schnitt: die **Buchung** dorthin, diese Regel bleibt hier, und der
/// Radius zieht in einen gemeinsamen Vertrag um. Der Auslöser ist der erste
/// Verbraucher außerhalb von `discovery`.
///
/// ## Seit P17 nur noch der Übersetzer
///
/// Die Regel selbst steht in `domain/fact_proximity_rules.dart`
/// ([decideFactTapAt]) und rechnet mit Metern, die Sammelgrenzen kommen aus
/// `application/fact_collect_limits.dart`. Diese Datei rechnet aus zwei
/// Koordinaten die Entfernung und reicht weiter; die Typen der Entscheidung
/// gibt sie weiter heraus, damit die Aufrufer nichts umstellen müssen.
library;

import 'package:fact_app/features/discovery/application/fact_collect_limits.dart';
import 'package:fact_app/features/discovery/domain/fact_proximity_rules.dart';
import 'package:fact_app/map/domain/map_position.dart';

export 'package:fact_app/features/discovery/domain/fact_proximity_rules.dart'
    show FactTapAction, FactTapDecision;

/// Ob bei [distanceInMeters] gesammelt wird: `<` den Radius des Servers
/// (E2, 50 m), nach E-67 ausschließend.
///
/// Eine Zahl statt zwei Koordinaten, weil der Fall „genau 50,0 Meter“ über
/// `MapPosition.distanceInMetersTo` nicht erreichbar ist (gemessen: eine
/// Bisektion springt bei 149,99999999998155 über 150 hinweg). Nur so ist der
/// Rand prüfbar.
bool factTapCollectsAt(double distanceInMeters) =>
    factCollectLimits.collectsAt(distanceInMeters);

/// Die Tipp-Regel für zwei Koordinaten, `screen-map.jsx:2129-2145`.
///
/// [user] ist `null`, solange keine Ortung vorliegt, und **dann wird nie
/// gesammelt**. Siehe den Kopf dieser Datei; das ist der Kern der Regel und
/// kein Randfall. [accuracyInMeters] und [speedInMetersPerSecond] stammen aus
/// derselben Ortung; was sie bewirken, steht an [decideFactTapAt].
FactTapDecision decideFactTap({
  required MapPosition? user,
  required double? accuracyInMeters,
  required MapPosition fact,
  double? speedInMetersPerSecond,
}) => decideFactTapAt(
  distanceInMeters: user?.distanceInMetersTo(fact),
  accuracyInMeters: accuracyInMeters,
  speedInMetersPerSecond: speedInMetersPerSecond,
  limits: factCollectLimits,
);
