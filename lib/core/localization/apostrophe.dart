/// [text] mit dem typografischen Apostroph ’ statt des geraden (E-738).
///
/// Die PWA schreibt mal so, mal so, und ihre Tabellen werden erzeugt. Darum
/// setzt ihn erst die Anzeige. Wer Getipptes mit einem Text vergleicht, schickt
/// beide Seiten hier durch: Eine Tastatur liefert meist den geraden.
String withCurlyApostrophes(String text) => text.replaceAll("'", '’');
