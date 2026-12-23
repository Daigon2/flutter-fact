/// Wo der Knopf „i“ der Kartenbibliothek liegt (E-248).
///
/// Er öffnet den Nachweis, den der Kachel-Dienst selbst mitliefert, und lässt
/// sich aus Dart nicht abschalten. Ohne Abstand lag er halb unter der Tab-Leiste
/// und halb neben dem Bildschirm. Er gehört zur nativen Karte: was die App
/// darüberlegt, muss diese Stelle frei lassen. Deshalb stehen die Maße hier, wo
/// sie auch die Features sehen dürfen.
library;

/// Der Platz, den die App ihm lässt, in beide Richtungen. Das Bild selbst misst
/// 21 auf Android (`maplibre_info_icon_default.xml`) und 22 auf iOS.
const double mapCreditButtonSize = 24;

/// Sein Abstand zum rechten Rand, bündig mit der Tab-Leiste.
const double mapCreditButtonInset = 12;

/// Auf der Hauptkarte: sein Abstand über der Tab-Leiste, wie beim Text daneben.
const double mapCreditButtonBottomGap = 4;

/// Auf der Karte im Creator liegt er oben rechts unter der Suchleiste, so weit
/// unter dem sicheren Rand. Unten deckte ihn die Karte mit „Diesen Ort nehmen“
/// zu. Die Suchleiste wächst mit der Schrift; [fieldTextSize] ist die Größe des
/// Textes darin, so wie er gezeichnet wird.
double mapSpotCreditButtonTop(double fieldTextSize) =>
    48 + 1.35 * fieldTextSize;

/// Die Schriftgröße im Suchfeld vor der Vergrößerung.
const double mapSpotFieldTextSize = 16;
