// ERZEUGT von tool/generate_curated_data.dart aus
// 02_Frontend/app/city-intros.jsx. Nicht von Hand bearbeiten.
//
// Drift prüfen: dart run tool/generate_curated_data.dart --check
// Neu erzeugen: dart run tool/generate_curated_data.dart

import 'package:fact_app/features/city/domain/entities/city_intro.dart';

/// Das Stadt-Intro je Slug.
const Map<String, CityIntro> cityIntrosBySlug = <String, CityIntro>{
  'muenchen': CityIntro(
    slug: 'muenchen',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'München', en: 'Munich'),
        body: CityIntroText(
          de: 'München ist Bayerns Hauptstadt und mit rund 1,5 Millionen Menschen die drittgrößte Stadt Deutschlands. Gegründet 1158 an der Isar, groß geworden unter 700 Jahren Wittelsbachern, heute Heimat von BMW und Siemens. Und in den Gassen der Altstadt stecken mehr Geschichten, als die meisten Münchner selbst kennen.',
          en: 'Munich is the capital of Bavaria and, with about 1.5 million people, Germany’s third largest city. Founded on the river Isar in 1158, it grew big under the Wittelsbach dynasty, which ruled for 700 years, and is home to BMW and Siemens today. And its old town lanes hide more stories than most locals know.',
        ),
        gradientStart: 0xFF1A3A5C,
        gradientEnd: 0xFF4A7FA5,
        image: CityIntroImage(
          url:
              'https://upload.wikimedia.org/wikipedia/commons/thumb/d/d1/Munich_-_View_from_Alter_Peter.jpg/1280px-Munich_-_View_from_Alter_Peter.jpg',
          credit: 'Andrew Parlette · CC BY 2.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Eine abgebrannte Brücke',
          en: 'A Bridge Set on Fire',
        ),
        body: CityIntroText(
          de: 'Herzog Heinrich der Löwe wollte am Salzhandel verdienen. Also ließ er 1158 die Isarbrücke des Freisinger Bischofs bei Föhring zerstören und baute flussaufwärts seine eigene. Der Kaiser segnete den Coup ab, und in der Urkunde taucht zum ersten Mal ein Ort namens Munichen auf: bei den Mönchen.',
          en: 'Duke Henry the Lion wanted a cut of the salt trade. In 1158 he had the Bishop of Freising’s bridge over the Isar destroyed and built his own a little upstream. The emperor approved the move, and the settlement document names a place called Munichen for the first time: by the monks.',
        ),
        chapter: CityIntroText(de: 'Wie alles anfing', en: 'How It All Began'),
        number: '1 / 4',
        gradientStart: 0xFF2C4A2E,
        gradientEnd: 0xFF7FA878,
        image: CityIntroImage(
          url:
              'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3b/Isar_Museumsinsel_Ludwigsbruecke_Muellersches_Volksbad-1.jpg/1280px-Isar_Museumsinsel_Ludwigsbruecke_Muellersches_Volksbad-1.jpg',
          credit: 'Rufus46 · CC BY-SA 3.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Vom Markt zur Königsstadt',
          en: 'From Market Town to Royal Capital',
        ),
        body: CityIntroText(
          de: 'Aus dem Markt wurde schnell eine Residenz: Ab 1255 regierten die Wittelsbacher von hier aus, 1806 machte Napoleon Bayern zum Königreich und München zur Königsstadt. Ludwig I. baute sie danach zur Kunststadt aus, mit Ludwigstraße, Pinakotheken und einer Universität, die er 1826 aus Landshut holte. An der Macht blieb die Familie bis 1918.',
          en: 'The market soon became a seat of power: the Wittelsbachs ruled from here from 1255, and in 1806 Napoleon made Bavaria a kingdom with Munich as its capital. Ludwig I then turned it into a city of art, with Ludwigstrasse, the Pinakotheken and a university he moved here from Landshut in 1826. The family stayed in power until 1918.',
        ),
        chapter: CityIntroText(de: 'Wie sie groß wurde', en: 'How It Grew'),
        number: '2 / 4',
        gradientStart: 0xFF3B1F5E,
        gradientEnd: 0xFF9B7FC7,
        image: CityIntroImage(
          url:
              'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/94/M%C3%BCnchen_Odeonsplatz_Ludwigstra%C3%9Fe_September_2020_1.jpg/1280px-M%C3%BCnchen_Odeonsplatz_Ludwigstra%C3%9Fe_September_2020_1.jpg',
          credit: 'Kajebi II · CC BY-SA 4.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Erst Trümmer, dann Olympia',
          en: 'First Rubble, Then the Olympics',
        ),
        body: CityIntroText(
          de: 'Die Nazis erklärten München zur „Hauptstadt der Bewegung“, am Ende des Krieges lag die Altstadt weitgehend in Trümmern. Die Stadt baute sie nach alten Plänen wieder auf, statt neu anzufangen. Den Aufbruch brachte Olympia 1972, überschattet vom Attentat auf die israelische Mannschaft, mit U-Bahn, Fußgängerzone und dem Olympiapark, dessen grüner Hügel aus dem Schutt der Bombennächte besteht.',
          en: 'The Nazis called Munich the “capital of the movement”, and by 1945 its old town lay largely in ruins. It was rebuilt to the old plans rather than replaced. The 1972 Olympics, overshadowed by the attack on the Israeli team, brought a metro, a pedestrian zone and the Olympic Park, whose green hill is built from wartime rubble.',
        ),
        chapter: CityIntroText(de: 'Der Wendepunkt', en: 'The Turning Point'),
        number: '3 / 4',
        gradientStart: 0xFF7C2D12,
        gradientEnd: 0xFFDC2626,
        image: CityIntroImage(
          url:
              'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/76/Olympiapark_M%C3%BCnchen_im_Fr%C3%BChjahr_mit_Olympiaturm.jpg/1280px-Olympiapark_M%C3%BCnchen_im_Fr%C3%BChjahr_mit_Olympiaturm.jpg',
          credit: 'Ursula Jaeger · CC BY-SA 4.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Surfen mitten in der Stadt',
          en: 'Surfing in the City Centre',
        ),
        body: CityIntroText(
          de: 'Heute stehen am Eisbach Surfer im Neoprenanzug Schlange, mitten in der Stadt, und im Biergarten sitzt der Bankberater neben der Studentin. Unter all dem liegen Hunderte Geschichten, die meisten nur ein paar Gehminuten vom Marienplatz entfernt. Fang mit dem Ballon an, der dir am nächsten ist.',
          en: 'Today surfers in wetsuits queue at the Eisbach in the middle of the city, and in the beer garden the banker sits next to the student. Beneath it all lie hundreds of stories, most of them a short walk from Marienplatz. Start with the balloon closest to you.',
        ),
        chapter: CityIntroText(de: 'Und heute', en: 'And Today'),
        number: '4 / 4',
        gradientStart: 0xFF0F766E,
        gradientEnd: 0xFF5EEAD4,
        image: CityIntroImage(
          url:
              'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/79/2013-07-16_Eisbach_Englischer_Garten_Munich_0320.jpg/1280px-2013-07-16_Eisbach_Englischer_Garten_Munich_0320.jpg',
          credit: 'Tobias Klenze · CC BY-SA 3.0 · Wikimedia Commons',
        ),
      ),
    ],
  ),
  'rom': CityIntro(
    slug: 'rom',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Rom', en: 'Rome'),
        body: CityIntroText(
          de: 'In Rom gehst du buchstäblich auf Geschichte. Das heutige Straßenniveau liegt vielerorts meterhoch über dem antiken, und unter deinen Schuhen schlafen gut zweitausend Jahre Stadt.',
          en: 'In Rome you are literally walking on history. In many places today’s streets sit metres above the ancient ones, and more than two thousand years of city lie under your shoes.',
        ),
        gradientStart: 0xFF7C2D12,
        gradientEnd: 0xFFD97706,
        image: CityIntroImage(
          url:
              'https://upload.wikimedia.org/wikipedia/commons/7/7e/Trevi_Fountain%2C_Rome%2C_Italy_2_-_May_2007.jpg',
          credit: 'Diliff · CC BY 3.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Eine Furt durch den Tiber',
          en: 'A Ford Across the Tiber',
        ),
        body: CityIntroText(
          de: 'Bei der Tiberinsel ließ sich der Fluss leicht überqueren, und hier lief die Salzstraße vom Meer ins Landesinnere vorbei. Die Hügel ringsum boten Schutz. Die Legende macht daraus Romulus, der die Stadt am 21. April 753 vor Christus auf dem Palatin gründete. Rom feiert diesen Geburtstag bis heute.',
          en: 'At Tiber Island the river was easy to cross, and the salt road from the coast passed right here, with hills around for protection. Legend turned this into Romulus founding the city on the Palatine on 21 April 753 BC. Rome still celebrates that birthday every year.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF1E3A8A,
        gradientEnd: 0xFF60A5FA,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Augustus und der Marmor',
          en: 'Augustus and the Marble',
        ),
        body: CityIntroText(
          de: 'Der erste Kaiser soll gesagt haben, er habe eine Stadt aus Ziegeln vorgefunden und hinterlasse eine aus Marmor. Augustus ließ Tempel, Foren und Wasserleitungen bauen. Sein Vertrauter Agrippa errichtete das erste Pantheon und die Aqua Virgo, deren Wasser bis heute fließt.',
          en: 'Rome’s first emperor is said to have found a city of brick and left one of marble. Augustus built temples, forums and aqueducts. His right-hand man Agrippa raised the first Pantheon and the Aqua Virgo, an aqueduct whose water still runs today.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF3B1F5E,
        gradientEnd: 0xFF9B7FC7,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Wasser umsonst an jeder Ecke',
          en: 'Free Water on Every Corner',
        ),
        body: CityIntroText(
          de: 'Überall stehen kleine gusseiserne Brunnen, die Römer nennen sie Nasoni, große Nasen. Rund 2500 davon gibt es, und das Wasser ist trinkbar und kostenlos. Halte den Finger unten auf den Auslauf, dann spritzt es oben aus einem Loch, perfekt zum Trinken.',
          en: 'Small cast iron fountains stand everywhere. Romans call them nasoni, big noses. There are about 2,500 of them, and the water is drinkable and free. Press a finger over the spout and the water shoots up from a little hole on top, just right for drinking.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF0F766E,
        gradientEnd: 0xFF5EEAD4,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Von Agrippa bis heute',
          en: 'From Agrippa to Today',
        ),
        body: CityIntroText(
          de: 'Die Aqua Virgo speist noch immer den Trevi-Brunnen, die Münzen darin gehen an die Caritas. Zehn Minuten weiter steht das Pantheon mit der größten Kuppel aus unbewehrtem Beton der Welt. Und am Forum siehst du, wie tief die alte Stadt liegt. Die Ballons führen dich hin.',
          en: 'The Aqua Virgo still feeds the Trevi Fountain, and the coins tossed in go to charity. Ten minutes on stands the Pantheon, still the largest unreinforced concrete dome in the world. At the Forum you see how deep the old city lies. The balloons will lead you there.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF7C2D12,
        gradientEnd: 0xFFF59E0B,
      ),
    ],
  ),
  'regensburg': CityIntro(
    slug: 'regensburg',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Regensburg', en: 'Regensburg'),
        body: CityIntroText(
          de: 'Regensburg ist die einzige erhaltene mittelalterliche Großstadt Deutschlands, findet die UNESCO und machte die Altstadt 2006 zum Welterbe. Über den Gassen stehen Wohntürme wie in der Toskana.',
          en: 'Regensburg is Germany’s only surviving medieval city of real size, says UNESCO, which made the old town a World Heritage Site in 2006. Above the lanes rise family towers you’d expect in Tuscany.',
        ),
        gradientStart: 0xFF78350F,
        gradientEnd: 0xFFD97706,
        image: CityIntroImage(
          url:
              'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a7/Regensburg_danube_night_jan25.jpg/1280px-Regensburg_danube_night_jan25.jpg',
          credit: 'Noahidsmith · CC BY-SA 4.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Das Lager am nördlichsten Punkt',
          en: 'The Camp at the Northern Tip',
        ),
        body: CityIntroText(
          de: 'Hier erreicht die Donau ihren nördlichsten Punkt, und der Regen mündet in sie. Für die Römer war das die ideale Grenzwacht. Unter Kaiser Mark Aurel entstand 179 das Legionslager Castra Regina, für rund 6000 Soldaten. Ein Torbogen davon steht noch mitten in der Altstadt.',
          en: 'This is where the Danube reaches its northernmost point and the river Regen flows into it. For the Romans it was the perfect frontier post. Under Emperor Marcus Aurelius, the legionary camp Castra Regina went up in 179 for some 6,000 soldiers. One of its gates still stands in the old town.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF1E3A8A,
        gradientEnd: 0xFF3B82F6,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Kaufleute, die nach oben bauten',
          en: 'Merchants Who Built Upwards',
        ),
        body: CityIntroText(
          de: 'Im Mittelalter handelten Regensburger Familien bis nach Venedig und Kiew. Ihren Reichtum zeigten sie mit Türmen, die oft mehr Prestige als Wohnraum boten. Der Goldene Turm ist mit rund 50 Metern der höchste. Später tagte hier von 1663 bis 1806 der Immerwährende Reichstag.',
          en: 'In the Middle Ages Regensburg families traded as far as Venice and Kyiv. They showed off their wealth with towers built more for prestige than living space. The Golden Tower, about 50 metres high, is the tallest. Later the Perpetual Diet of the Holy Roman Empire met here from 1663 to 1806.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF713F12,
        gradientEnd: 0xFFCA8A04,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Würstl seit dem Brückenbau',
          en: 'Sausages Since the Bridge Was Built',
        ),
        body: CityIntroText(
          de: 'Am Donauufer qualmt die Wurstkuchl, die als älteste Bratwurstküche der Welt gilt. Sie entstand als Garküche für die Arbeiter an der Steinernen Brücke im 12. Jahrhundert. Die Würstl kommen auf Kraut und Senf aus eigener Herstellung, gegessen wird an langen Bänken draußen.',
          en: 'On the riverbank the Wurstkuchl is smoking away, said to be the oldest sausage kitchen in the world. It started as a cook shop for the workers building the Stone Bridge in the 12th century. The sausages come on sauerkraut with house-made mustard, eaten at long benches outside.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF7C2D12,
        gradientEnd: 0xFFDC2626,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Brücke, Tor und Dom',
          en: 'Bridge, Gate and Cathedral',
        ),
        body: CityIntroText(
          de: 'Geh über die Steinerne Brücke, über 850 Jahre alt und Vorbild für die Prager Karlsbrücke. Die Porta Praetoria zeigt dir das Römerlager, der gotische Dom St. Peter die Zeit der reichen Händler. Alles liegt in wenigen Minuten Abstand, und die Ballons auf der Karte warten schon.',
          en: 'Walk across the Stone Bridge, more than 850 years old and a model for Prague’s Charles Bridge. The Porta Praetoria shows you the Roman camp. The Gothic cathedral of St Peter tells of the rich merchants who paid for it. Everything is a few minutes apart, and the balloons on your map are waiting.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF1E3A5F,
        gradientEnd: 0xFF5B8DB8,
      ),
    ],
  ),
  'weimar': CityIntro(
    slug: 'weimar',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Weimar', en: 'Weimar'),
        body: CityIntroText(
          de: 'Weimar hat nur rund 65.000 Einwohner und trotzdem mehr deutsche Geschichte als manche Hauptstadt. Goethe und Schiller lebten hier, das Bauhaus begann hier, und 1919 bekam die erste deutsche Republik ihren Namen von dieser Stadt.',
          en: 'Weimar has only about 65,000 residents and still holds more German history than many capitals. Goethe and Schiller lived here, the Bauhaus started here, and in 1919 Germany’s first republic took its name from this town.',
        ),
        gradientStart: 0xFF365314,
        gradientEnd: 0xFF84CC16,
        image: CityIntroImage(
          url:
              'https://upload.wikimedia.org/wikipedia/commons/thumb/2/2d/Panorama_Weimar-.jpg/1280px-Panorama_Weimar-.jpg',
          credit: 'Raimond Spekking · CC BY-SA 4.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Eine kleine Residenz an der Ilm',
          en: 'A Small Court on the Ilm',
        ),
        body: CityIntroText(
          de: 'Weimar war nie groß oder reich. Es war Residenz der Herzöge von Sachsen-Weimar, ein Hof an der Ilm mit Schloss und Park. Gerade das machte es interessant: Ein kleiner Hof brauchte Glanz, und den holte er sich nicht mit Armeen, sondern mit Dichtern, Musikern und Gelehrten.',
          en: 'Weimar was never big or rich. It was the seat of the dukes of Saxe-Weimar, a court on the river Ilm with a palace and a park. That was the point: a small court needed prestige, and it got it with poets, musicians and scholars instead of armies.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF1E3A8A,
        gradientEnd: 0xFF60A5FA,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Eine Herzogin holt die Dichter',
          en: 'A Duchess Brings In the Poets',
        ),
        body: CityIntroText(
          de: 'Anna Amalia wurde mit 18 Jahren Witwe und regierte für ihren Sohn. Sie holte den Dichter Wieland als Lehrer an den Hof, ihr Sohn Carl August lud 1775 den jungen Goethe ein. Der blieb 57 Jahre. Ihre Bibliothek brannte 2004, rund 50.000 Bücher gingen verloren.',
          en: 'Anna Amalia was widowed at 18 and ruled for her young son. She brought the poet Wieland to court as his tutor, and her son Carl August invited the young Goethe in 1775. He stayed 57 years. Her library burned in 2004, and about 50,000 books were lost.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF581C87,
        gradientEnd: 0xFFA855F7,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Zwei Dichter, gleich groß gemacht',
          en: 'Two Poets Made Equal',
        ),
        body: CityIntroText(
          de: 'Vor dem Nationaltheater stehen Goethe und Schiller nebeneinander, beide gleich groß. In Wirklichkeit war Schiller gut zehn Zentimeter größer. Der Bildhauer Ernst Rietschel glich das 1857 aus, damit keiner kleiner wirkt. Im selben Theater tagte 1919 die Nationalversammlung, deshalb Weimarer Republik.',
          en: 'Outside the National Theatre, Goethe and Schiller stand side by side at the same height. In real life Schiller was noticeably taller. The sculptor Ernst Rietschel evened them out in 1857 so neither looks smaller. The same theatre hosted the 1919 National Assembly, hence the Weimar Republic.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF7C2D12,
        gradientEnd: 0xFFEA580C,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Vom Frauenplan auf den Ettersberg',
          en: 'From Frauenplan to Ettersberg',
        ),
        body: CityIntroText(
          de: 'Goethes Wohnhaus am Frauenplan sieht aus, als wäre er gerade aus dem Haus. Die Anna Amalia Bibliothek mit ihrem Rokokosaal liegt fünf Minuten entfernt, das Bauhaus-Museum ein paar Straßen weiter. Und oben auf dem Ettersberg die Gedenkstätte Buchenwald, die zu Weimar genauso gehört.',
          en: 'Goethe’s house on Frauenplan looks as if he just stepped out. The Anna Amalia Library with its Rococo hall is five minutes away, the Bauhaus Museum a few streets further. And up on the Ettersberg hill lies the Buchenwald Memorial, which is just as much a part of Weimar.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF1E3A5F,
        gradientEnd: 0xFF5B8DB8,
      ),
    ],
  ),
  'goettingen': CityIntro(
    slug: 'goettingen',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Göttingen', en: 'Göttingen'),
        body: CityIntroText(
          de: 'Göttingen ist weniger eine Stadt mit Universität als eine Universität mit Stadt drumherum. Fast jeder vierte Mensch hier studiert, und mehr als 40 Nobelpreisträger haben hier gelebt, gelehrt oder studiert.',
          en: 'Göttingen is less a town with a university than a university with a town around it. Almost one in four people here is a student, and more than 40 Nobel laureates have lived, taught or studied here.',
        ),
        gradientStart: 0xFF1E3A8A,
        gradientEnd: 0xFF6366F1,
        image: CityIntroImage(
          url:
              'https://upload.wikimedia.org/wikipedia/commons/8/8a/Goettingen_Marktplatz_Oct06_Antilived.jpg',
          credit: 'Daniel Schwen · CC BY 2.5 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Ein König braucht Akademiker',
          en: 'A King Needs Graduates',
        ),
        body: CityIntroText(
          de: 'Als Dorf Gutingi wird der Ort 953 erwähnt, im Mittelalter war er Hansestadt im Leinetal. Den Sprung machte er 1737: Georg II., König von Großbritannien und Kurfürst von Hannover, wollte eine eigene Landesuniversität und wählte das gut erreichbare Göttingen. Sie heißt nach ihm Georgia Augusta.',
          en: 'The village of Gutingi is first mentioned in 953, and in the Middle Ages it was a Hanseatic town in the Leine valley. Its big moment came in 1737, when George II, King of Great Britain and Elector of Hanover, wanted his own university and picked well-connected Göttingen. It is still called Georgia Augusta after him.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF365314,
        gradientEnd: 0xFF84CC16,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Gauß telegrafiert über die Dächer',
          en: 'Gauss Sends a Telegram Over the Roofs',
        ),
        body: CityIntroText(
          de: 'Carl Friedrich Gauß leitete fast 50 Jahre die Sternwarte. 1833 spannte er mit dem Physiker Wilhelm Weber einen Draht über die Dächer der Stadt, von der Sternwarte zum Physikalischen Institut. Darüber schickten sie elektrische Signale, eine der ersten Telegrafenleitungen der Welt.',
          en: 'Carl Friedrich Gauss ran the observatory for almost 50 years. In 1833 he and the physicist Wilhelm Weber strung a wire across the town’s rooftops from the observatory to the physics institute. They sent electrical signals along it, one of the first telegraph lines in the world.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF0F172A,
        gradientEnd: 0xFF475569,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Das meistgeküsste Mädchen',
          en: 'The Most Kissed Girl',
        ),
        body: CityIntroText(
          de: 'Auf dem Marktbrunnen steht das Gänseliesel. Wer in Göttingen seinen Doktor macht, klettert hinauf, küsst die Bronzefigur und bringt ihr Blumen. Die Stadt hat das 1926 sogar verboten, gehalten hat sich daran nie jemand. Wenn du Leute in Talar und Hut am Brunnen siehst, weißt du warum.',
          en: 'On the market fountain stands the Gänseliesel, the goose girl. Anyone earning a doctorate in Göttingen climbs up, kisses the bronze figure and leaves her flowers. The town even banned it in 1926, and nobody ever obeyed. If you see people in gowns and hats at the fountain, now you know why.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF9D174D,
        gradientEnd: 0xFFF472B6,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Brunnen, Aula und Wall',
          en: 'Fountain, Great Hall and Ramparts',
        ),
        body: CityIntroText(
          de: 'Fang am Gänseliesel vor dem Alten Rathaus an. Von dort sind es wenige Minuten zur Aula am Wilhelmsplatz und zur alten Sternwarte. Auf dem baumbestandenen Wall kannst du die ganze Altstadt umrunden, und an vielen Häusern verraten Gedenktafeln, welcher Gelehrte hier gewohnt hat.',
          en: 'Start at the Gänseliesel in front of the Old Town Hall. From there it’s a few minutes to the Great Hall on Wilhelmsplatz and the old observatory. The tree-lined ramparts take you all the way around the old town, and plaques on many houses tell you which scholar lived there.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF1E3A5F,
        gradientEnd: 0xFF5B8DB8,
      ),
    ],
  ),
  'nuernberg': CityIntro(
    slug: 'nuernberg',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Nürnberg', en: 'Nuremberg'),
        body: CityIntroText(
          de: 'Nürnberg zeigt beide Gesichter seiner Geschichte. Über der Altstadt aus rotem Sandstein thront die Kaiserburg, und am Stadtrand lässt die Stadt das Reichsparteitagsgelände bewusst stehen, als Ort zum Lernen.',
          en: 'Nuremberg shows both faces of its history. The Imperial Castle towers over an old town of red sandstone, and on the edge of the city the former Nazi rally grounds are kept standing on purpose, as a place to learn.',
        ),
        gradientStart: 0xFF7C2D12,
        gradientEnd: 0xFFB45309,
        image: CityIntroImage(
          url:
              'https://upload.wikimedia.org/wikipedia/commons/thumb/b/bf/N%C3%BCrnberger_Burg_im_Herbst_2013.jpg/1280px-N%C3%BCrnberger_Burg_im_Herbst_2013.jpg',
          credit: 'DALIBRI · CC BY-SA 3.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Eine Burg auf dem Felsen',
          en: 'A Castle on the Rock',
        ),
        body: CityIntroText(
          de: '1050 taucht Nürnberg erstmals in einer Urkunde auf, gebaut um eine Burg auf einem Sandsteinfelsen über der Pegnitz. Kaiser zogen hier gern ein. Die Goldene Bulle von 1356 legte fest, dass jeder neue König seinen ersten Reichstag in Nürnberg abhält. Von 1424 bis 1796 lagen hier die Reichskleinodien.',
          en: 'Nuremberg first appears in a document in 1050, built around a castle on a sandstone rock above the river Pegnitz. Emperors liked staying here. The Golden Bull of 1356 ruled that every new king should hold his first imperial diet in Nuremberg, and from 1424 to 1796 the imperial regalia were kept here.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF78350F,
        gradientEnd: 0xFFD97706,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Dürer malt sich selbst',
          en: 'Dürer Paints Himself',
        ),
        body: CityIntroText(
          de: 'Albrecht Dürer wurde 1471 hier geboren und machte Nürnberg zum Zentrum der Kunst nördlich der Alpen. Im Jahr 1500 malte er sich frontal, mit langen Locken, so wie damals nur Christus gemalt wurde. Sein Haus am Tiergärtnertor kannst du heute noch besuchen.',
          en: 'Albrecht Dürer was born here in 1471 and made Nuremberg the centre of art north of the Alps. In 1500 he painted himself facing straight out with long curls, a pose reserved for images of Christ at the time. His house by the Tiergärtner Gate is open to visitors.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF3F3F46,
        gradientEnd: 0xFFA1A1AA,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Würstchen in Fingergröße',
          en: 'Finger-Sized Sausages',
        ),
        body: CityIntroText(
          de: 'Eine echte Nürnberger Rostbratwurst ist nur sieben bis neun Zentimeter lang, und so steht es sogar im EU-Herkunftsschutz. Man bestellt sie zu sechst, acht oder zwölft. Die Legende sagt, sie seien so klein, damit man sie nach der Sperrstunde durchs Schlüsselloch reichen konnte.',
          en: 'A real Nuremberg sausage is only seven to nine centimetres long, which is written into its EU protected status. You order them by six, eight or twelve. Legend says they were made so small that they could be passed through a keyhole after curfew.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF7C2D12,
        gradientEnd: 0xFFDC2626,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Vom Hauptmarkt zur Burg',
          en: 'From the Main Market to the Castle',
        ),
        body: CityIntroText(
          de: 'Am Hauptmarkt steht der Schöne Brunnen, dreh den Messingring im Gitter, das soll Glück bringen. Von dort geht es bergauf zum Dürer-Haus und zur Kaiserburg. Für das Dokumentationszentrum am Reichsparteitagsgelände nimmst du besser die Straßenbahn, es liegt im Südosten.',
          en: 'On the Main Market stands the Beautiful Fountain. Turn the brass ring in its railing for luck. From there it’s uphill to Dürer’s house and the Imperial Castle. For the Documentation Centre at the former rally grounds in the southeast, take the tram.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF1E3A5F,
        gradientEnd: 0xFF5B8DB8,
      ),
    ],
  ),
  'passau': CityIntro(
    slug: 'passau',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Passau', en: 'Passau'),
        body: CityIntroText(
          de: 'In Passau treffen sich drei Flüsse, und du siehst es mit eigenen Augen. Der grüne Inn, die blaue Donau und die dunkle Ilz fließen an der Spitze der Altstadt noch ein Stück nebeneinander her.',
          en: 'Three rivers meet in Passau, and you can see it with your own eyes. The green Inn, the blue Danube and the dark Ilz run side by side for a while at the tip of the old town.',
        ),
        gradientStart: 0xFF0C4A6E,
        gradientEnd: 0xFF0EA5E9,
        image: CityIntroImage(
          url:
              'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/bf/Dreifl%C3%BCsseeck-Passau-Aerial_%28P1140080E%29.jpg/1280px-Dreifl%C3%BCsseeck-Passau-Aerial_%28P1140080E%29.jpg',
          credit: 'Hgmichna · CC0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Ein Römerlager gibt den Namen',
          en: 'A Roman Camp Gives the Name',
        ),
        body: CityIntroText(
          de: 'Auf der schmalen Landzunge zwischen Donau und Inn lag schon eine keltische Siedlung. Die Römer bauten hier ein Lager und stationierten eine Truppe aus Batavern, daher hieß der Ort Batavis. Aus Batavis wurde Passau. 739 machte Bonifatius den Ort zum Bischofssitz.',
          en: 'A Celtic settlement already sat on the narrow tongue of land between the Danube and the Inn. The Romans built a fort here and stationed a unit of Batavians, so the place was called Batavis, which became Passau. In 739 Saint Boniface made it the seat of a bishop.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF1E3A8A,
        gradientEnd: 0xFF3B82F6,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Italiener bauen die Stadt neu',
          en: 'Italians Rebuild the Town',
        ),
        body: CityIntroText(
          de: 'Jahrhundertelang regierten hier Fürstbischöfe. Nach dem großen Stadtbrand von 1662 holten sie italienische Baumeister wie Carlo Lurago, die Dom und Gassen im Barock neu aufbauten. Deshalb wirkt Passau stellenweise eher wie eine Stadt am Mittelmeer als in Niederbayern.',
          en: 'Prince-bishops ruled here for centuries. After the great fire of 1662 they brought in Italian master builders such as Carlo Lurago, who rebuilt the cathedral and the lanes in Baroque style. That’s why parts of Passau feel more Mediterranean than Lower Bavarian.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF581C87,
        gradientEnd: 0xFFA855F7,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Die Striche am Rathaus',
          en: 'The Marks on the Town Hall',
        ),
        body: CityIntroText(
          de: 'Schau dir die Wand des Alten Rathauses an. Dort sind die großen Hochwasser markiert, manche über deinem Kopf. 1501 stand das Wasser am höchsten, 2013 fehlte nicht viel: 12,89 Meter. Die drei Flüsse, die Passau groß gemacht haben, kommen gelegentlich bis in die Wohnzimmer.',
          en: 'Take a look at the wall of the Old Town Hall. The great floods are marked there, some above your head. The water peaked in 1501, and 2013 came close at 12.89 metres. The three rivers that made Passau rich sometimes come right into people’s living rooms.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF0F766E,
        gradientEnd: 0xFF2DD4BF,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Spitze, Dom und Festung',
          en: 'Point, Cathedral and Fortress',
        ),
        body: CityIntroText(
          de: 'Lauf bis zum Dreiflüsseeck an der Ortsspitze, dort siehst du die Farben der Flüsse am besten. Im Dom St. Stephan steht eine der größten Kirchenorgeln der Welt, mittags gibt es im Sommer Konzerte. Gegenüber über der Donau thront die Veste Oberhaus.',
          en: 'Walk to the Dreiflüsseeck at the tip of the old town, where the river colours show best. St Stephen’s Cathedral holds one of the largest church organs in the world, with noon concerts in summer. Across the Danube the Veste Oberhaus fortress looks down on it all.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF1E3A5F,
        gradientEnd: 0xFF5B8DB8,
      ),
    ],
  ),
  'wien': CityIntro(
    slug: 'wien',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Wien', en: 'Vienna'),
        body: CityIntroText(
          de: 'Wien nimmt sich Zeit. Im Kaffeehaus darfst du mit einer einzigen Melange stundenlang sitzen, Zeitung lesen und nichts weiter bestellen. Österreich führt die Wiener Kaffeehauskultur als immaterielles Kulturerbe.',
          en: 'Vienna takes its time. In a coffee house you may sit for hours over a single Melange, reading the papers without ordering anything else. Austria lists Viennese coffee house culture as intangible cultural heritage.',
        ),
        gradientStart: 0xFF7F1D1D,
        gradientEnd: 0xFFDC2626,
        image: CityIntroImage(
          url:
              'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/33/Wien%2C_Stephansdom%2C_Blick_vom_S%C3%BCdturm_--_2018_--_3271-3.jpg/1280px-Wien%2C_Stephansdom%2C_Blick_vom_S%C3%BCdturm_--_2018_--_3271-3.jpg',
          credit: 'Dietmar Rabich · CC BY-SA 4.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Ein Grenzposten an der Donau',
          en: 'A Frontier Post on the Danube',
        ),
        body: CityIntroText(
          de: 'Die Römer bauten hier um das Jahr 100 das Legionslager Vindobona, direkt an der Donaugrenze ihres Reiches. Der Platz war klug gewählt: Der Fluss lieferte Schutz und Handelsweg, und die alte Bernsteinstraße von der Ostsee zur Adria kreuzte nicht weit entfernt.',
          en: 'Around the year 100 the Romans built the legionary camp of Vindobona here, right on the Danube frontier of their empire. It was a smart choice: the river offered protection and a trade route, and the old Amber Road from the Baltic to the Adriatic crossed nearby.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF1E3A8A,
        gradientEnd: 0xFF3B82F6,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Der Kaiser reißt die Mauern ab',
          en: 'The Emperor Tears Down the Walls',
        ),
        body: CityIntroText(
          de: 'Die Habsburger regierten über 600 Jahre von Wien aus. Kaiser Franz Joseph saß 68 Jahre auf dem Thron, so lange wie kaum ein Monarch. 1857 ließ er die Stadtmauern schleifen. An ihrer Stelle entstand die Ringstraße mit Oper, Parlament, Rathaus und Museen.',
          en: 'The Habsburgs ruled from Vienna for more than 600 years. Emperor Franz Joseph sat on the throne for 68 years, longer than almost any monarch. In 1857 he had the city walls torn down. In their place came the Ringstrasse, lined with the opera, parliament, city hall and museums.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF713F12,
        gradientEnd: 0xFFCA8A04,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Weinberge in der Hauptstadt',
          en: 'Vineyards in the Capital',
        ),
        body: CityIntroText(
          de: 'Wien ist eine der wenigen Hauptstädte, in denen Wein in großem Stil wächst, auf rund 600 Hektar innerhalb der Stadtgrenze. Der Wiener Gemischte Satz, mehrere Rebsorten aus einem Weingarten, ist eine Spezialität. Ausgeschenkt wird beim Heurigen, wo der Winzer seinen eigenen Wein verkauft.',
          en: 'Vienna is one of the few capitals where wine is grown on a serious scale, on about 600 hectares inside the city limits. Its speciality is the Gemischter Satz, several grape varieties from one vineyard. You drink it at a Heuriger, a tavern where the winemaker pours his own wine.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF365314,
        gradientEnd: 0xFF84CC16,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Dom, Ring und Hofburg',
          en: 'Cathedral, Ring and Hofburg',
        ),
        body: CityIntroText(
          de: 'Beginne am Stephansdom, den die Wiener Steffl nennen. Von dort sind es zehn Minuten zur Hofburg, wo die Habsburger lebten. Die Ringstraße fährst du am bequemsten mit der Straßenbahn ab und siehst ihre Prachtbauten vom Fenster aus. Die Ballons zeigen dir, was dazwischen liegt.',
          en: 'Start at St Stephen’s Cathedral, which Viennese call the Steffl. From there it’s ten minutes to the Hofburg, where the Habsburgs lived. The Ringstrasse is easiest by tram, with its grand buildings passing by the window. The balloons show you what lies in between.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF1E3A5F,
        gradientEnd: 0xFF5B8DB8,
      ),
    ],
  ),
  'salzburg': CityIntro(
    slug: 'salzburg',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Salzburg', en: 'Salzburg'),
        body: CityIntroText(
          de: 'Salzburg trägt seinen Reichtum im Namen. Salz aus den Bergen und Zölle auf der Salzach machten aus einer Bischofsstadt ein kleines Rom nördlich der Alpen, mit Kuppeln, Plätzen und einer Festung darüber.',
          en: 'Salzburg carries its fortune in its name. Salt from the mountains and tolls on the river Salzach turned a bishop’s town into a little Rome north of the Alps, with domes, squares and a fortress above it all.',
        ),
        gradientStart: 0xFF7C2D12,
        gradientEnd: 0xFFEA580C,
        image: CityIntroImage(
          url:
              'https://upload.wikimedia.org/wikipedia/commons/thumb/9/91/Salzburg_%2848489551981%29.jpg/1280px-Salzburg_%2848489551981%29.jpg',
          credit: 'Jorge Franganillo · CC BY 2.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Ein Mönch und das weiße Gold',
          en: 'A Monk and the White Gold',
        ),
        body: CityIntroText(
          de: 'Hier stand schon die Römerstadt Iuvavum. Um das Jahr 700 kam der Mönch Rupert, gründete das Kloster St. Peter und bekam vom bayerischen Herzog Anteile an den Salzquellen. Salz war damals so wertvoll wie Gold, und mit ihm wuchs die Macht der Salzburger Bischöfe.',
          en: 'The Roman town of Iuvavum stood here first. Around the year 700 the monk Rupert arrived, founded St Peter’s Abbey and received a share of the salt springs from the Duke of Bavaria. Salt was then as precious as gold, and the power of Salzburg’s bishops grew with it.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF1E3A8A,
        gradientEnd: 0xFF60A5FA,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Ein Erzbischof mit 15 Kindern',
          en: 'An Archbishop With 15 Children',
        ),
        body: CityIntroText(
          de: 'Wolf Dietrich von Raitenau wurde 1587 Erzbischof und wollte Salzburg wie Rom. Nach dem Dombrand 1598 ließ er ganze Häuserzeilen abreißen, um Platz für große Plätze zu schaffen. Für seine Lebensgefährtin Salome Alt, mit der er 15 Kinder hatte, baute er das Schloss Mirabell.',
          en: 'Wolf Dietrich von Raitenau became archbishop in 1587 and wanted Salzburg to look like Rome. After the cathedral fire of 1598 he cleared whole rows of houses to make room for grand squares. For his partner Salome Alt, with whom he had 15 children, he built Mirabell Palace.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF581C87,
        gradientEnd: 0xFFA855F7,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Mozart in Silberpapier',
          en: 'Mozart in Silver Foil',
        ),
        body: CityIntroText(
          de: 'Mozart wurde 1756 in der Getreidegasse geboren, und heute ist er überall, vor allem in Schokolade. Die erste Mozartkugel erfand der Konditor Paul Fürst 1890. Die Originale aus seiner Konditorei erkennst du am silberblauen Papier, alle anderen sind Nachahmungen.',
          en: 'Mozart was born on Getreidegasse in 1756, and today he’s everywhere, mostly in chocolate. The first Mozartkugel was created by the confectioner Paul Fürst in 1890. The originals from his shop come in silver and blue foil. Everything else is an imitation.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF1E3A5F,
        gradientEnd: 0xFF94A3B8,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Gasse, Festung und Garten',
          en: 'Lane, Fortress and Garden',
        ),
        body: CityIntroText(
          de: 'In der Getreidegasse hängen schmiedeeiserne Zunftschilder über jedem Laden, und in Nummer 9 liegt Mozarts Geburtshaus. Über allem steht die Festung Hohensalzburg, eine der größten erhaltenen Burgen Europas. Auf der anderen Seite der Salzach wartet der Mirabellgarten mit Blick auf Dom und Festung.',
          en: 'On Getreidegasse wrought iron guild signs hang over every shop, and number 9 is Mozart’s birthplace. Above it all stands Hohensalzburg Fortress, one of the largest surviving castles in Europe. Across the Salzach, the Mirabell Gardens frame the cathedral and the fortress.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF713F12,
        gradientEnd: 0xFFCA8A04,
      ),
    ],
  ),
  'heidelberg': CityIntro(
    slug: 'heidelberg',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Heidelberg', en: 'Heidelberg'),
        body: CityIntroText(
          de: 'Heidelberg hat die älteste Universität Deutschlands und ein Schloss, das gerade als Ruine berühmt wurde. Die Romantiker haben es so geliebt, dass niemand es je wieder aufgebaut hat.',
          en: 'Heidelberg has Germany’s oldest university and a castle that became famous precisely because it stayed a ruin. The Romantic poets loved it so much that nobody ever rebuilt it.',
        ),
        gradientStart: 0xFF7F1D1D,
        gradientEnd: 0xFFB91C1C,
        image: CityIntroImage(
          url:
              'https://upload.wikimedia.org/wikipedia/commons/thumb/3/37/K%C3%B6nigstuhl%2C_Heidelberg%2C_U-17.jpg/1280px-K%C3%B6nigstuhl%2C_Heidelberg%2C_U-17.jpg',
          credit: 'Jörg Braukmann · CC BY-SA 4.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Wo der Neckar das Tal verlässt',
          en: 'Where the Neckar Leaves the Valley',
        ),
        body: CityIntroText(
          de: 'Hier tritt der Neckar aus dem engen Odenwald in die weite Rheinebene. Wer diesen Ausgang kontrollierte, kontrollierte Fluss und Straße. Die Kurfürsten von der Pfalz machten Heidelberg zu ihrer Residenz, und Ruprecht I. gründete 1386 die Universität, die erste im heutigen Deutschland.',
          en: 'This is where the Neckar leaves the narrow Odenwald hills for the wide Rhine plain. Whoever held this gap held both river and road. The Electors Palatine made Heidelberg their residence, and Rupert I founded the university in 1386, the first in today’s Germany.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF14532D,
        gradientEnd: 0xFF4ADE80,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Eine Prinzessin und ein Krieg',
          en: 'A Princess and a War',
        ),
        body: CityIntroText(
          de: 'Liselotte von der Pfalz wuchs im Heidelberger Schloss auf und heiratete den Bruder Ludwigs XIV. Nach dem Tod ihres Bruders beanspruchte Frankreich in ihrem Namen die Pfalz. Im folgenden Krieg sprengten französische Truppen 1689 und 1693 das Schloss und brannten die Stadt nieder.',
          en: 'Liselotte of the Palatinate grew up in Heidelberg Castle and married the brother of Louis XIV. When her own brother died, France claimed the Palatinate in her name. In the war that followed, French troops blew up the castle and burned the town in 1689 and 1693.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF581C87,
        gradientEnd: 0xFFA855F7,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Ein Gefängnis zum Angeben',
          en: 'A Jail to Brag About',
        ),
        body: CityIntroText(
          de: 'Bis 1914 hatte die Universität ihr eigenes Gefängnis, den Studentenkarzer. Wer nachts randalierte oder sich duellierte, saß hier einige Tage ein. Eine Strafe war das kaum: Der Aufenthalt galt als Ehre, und die Insassen bemalten Wände und Decken. Die Bilder kannst du heute besichtigen.',
          en: 'Until 1914 the university had its own jail, the Student Prison. Students caught brawling at night or duelling spent a few days inside. It was hardly a punishment: a stay was a badge of honour, and inmates covered walls and ceilings with paintings you can still visit today.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF3F3F46,
        gradientEnd: 0xFFA1A1AA,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Brücke, Schloss und Philosophenweg',
          en: 'Bridge, Castle and Philosophers’ Walk',
        ),
        body: CityIntroText(
          de: 'Über die Alte Brücke kommst du zum Brückenaffen, den man berühren soll, um wiederzukommen. Oben im Schloss liegt das Große Fass, das über 200.000 Liter Wein fasst. Den schönsten Blick auf beides hast du vom Philosophenweg auf der anderen Neckarseite.',
          en: 'Cross the Old Bridge to the Bridge Monkey, which you should touch if you want to come back. Up in the castle sits the Great Barrel, holding more than 200,000 litres of wine. The best view of both is from the Philosophers’ Walk across the Neckar.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF1E3A5F,
        gradientEnd: 0xFF5B8DB8,
      ),
    ],
  ),
  'bologna': CityIntro(
    slug: 'bologna',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Bologna', en: 'Bologna'),
        body: CityIntroText(
          de: 'Die Italiener nennen Bologna die Gelehrte, die Fette und die Rote. Gemeint sind die älteste Universität Europas, eine Küche, nach der die halbe Welt ihre Nudelsoße benennt, und das Ziegelrot der Dächer.',
          en: 'Italians call Bologna the learned one, the fat one and the red one. That’s Europe’s oldest university, a kitchen the world named its pasta sauce after, and the brick red of its rooftops.',
        ),
        gradientStart: 0xFF9A3412,
        gradientEnd: 0xFFF97316,
        image: CityIntroImage(
          url:
              'https://upload.wikimedia.org/wikipedia/commons/thumb/d/dd/Torri_di_Bologna%2C_Bologna.jpg/1280px-Torri_di_Bologna%2C_Bologna.jpg',
          credit: 'Fabio Ciminelli · CC BY-SA 4.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Am Fuß des Apennin',
          en: 'At the Foot of the Apennines',
        ),
        body: CityIntroText(
          de: 'Bologna liegt dort, wo die Poebene auf den Apennin trifft. Die Etrusker nannten ihre Siedlung Felsina, die Römer gründeten 189 vor Christus die Kolonie Bononia an der Via Aemilia. Wer von Norditalien nach Florenz oder Rom wollte, kam hier vorbei, und das ist bis heute so.',
          en: 'Bologna sits where the Po plain meets the Apennine mountains. The Etruscans called their settlement Felsina, and in 189 BC the Romans founded the colony of Bononia on the Via Aemilia. Anyone travelling from northern Italy to Florence or Rome passed through here, and they still do.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF1E3A8A,
        gradientEnd: 0xFF3B82F6,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Familien bauen um die Wette',
          en: 'Families Racing Upwards',
        ),
        body: CityIntroText(
          de: 'Im Mittelalter bauten reiche Familien Türme, um Macht zu zeigen. Bologna hatte vielleicht hundert davon. Am bekanntesten sind die beiden an der Piazza di Porta Ravegnana: Der Turm der Asinelli ist 97 Meter hoch, die kleinere Garisenda neigt sich so stark, dass sie seit 2023 abgesperrt ist.',
          en: 'In the Middle Ages rich families built towers to show off their power, and Bologna may have had around a hundred. The best known pair stands at Piazza di Porta Ravegnana: the Asinelli tower rises 97 metres, while the smaller Garisenda leans so far that it has been fenced off since 2023.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF7C2D12,
        gradientEnd: 0xFFDC2626,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Kilometer unter Dach',
          en: 'Miles Under Cover',
        ),
        body: CityIntroText(
          de: 'In Bologna brauchst du keinen Regenschirm. Rund 62 Kilometer Laubengänge, die Portici, ziehen sich durch die Stadt, seit 2021 sind sie Welterbe. Der längste führt fast vier Kilometer mit 666 Bögen hinauf zur Wallfahrtskirche San Luca, ganz ohne Regen auf dem Kopf.',
          en: 'You don’t need an umbrella in Bologna. About 62 kilometres of arcades, the portici, run through the city, a World Heritage Site since 2021. The longest climbs almost four kilometres under 666 arches up to the sanctuary of San Luca without a drop of rain on your head.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF713F12,
        gradientEnd: 0xFFD97706,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Piazza, Türme und Hörsaal',
          en: 'Piazza, Towers and Lecture Hall',
        ),
        body: CityIntroText(
          de: 'Fang an der Piazza Maggiore beim Neptunbrunnen an. Fünf Minuten weiter stehen die zwei Türme. Im Archiginnasio, dem alten Sitz der Universität, kannst du das Anatomische Theater aus Holz besichtigen, wo Studenten im 17. Jahrhundert Sektionen verfolgten. Die Ballons zeigen dir den Rest.',
          en: 'Start at Piazza Maggiore by the Neptune Fountain. Five minutes on stand the two towers. In the Archiginnasio, the university’s old home, you can visit the wooden Anatomical Theatre where students watched dissections in the 17th century. The balloons show you the rest.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF1E3A5F,
        gradientEnd: 0xFF5B8DB8,
      ),
    ],
  ),
  'piran': CityIntro(
    slug: 'piran',
    cards: <CityIntroCard>[
      CityIntroCard(
        title: CityIntroText(de: 'Piran', en: 'Piran'),
        body: CityIntroText(
          de: 'Piran ist ein Stück Venedig auf einer Landzunge in Slowenien. Der Hauptplatz trägt den Namen eines Geigers, und von der alten Stadtmauer siehst du an klaren Tagen bis zu den Alpen.',
          en: 'Piran is a piece of Venice on a narrow headland in Slovenia. Its main square is named after a violinist, and on clear days the old town walls give you a view all the way to the Alps.',
        ),
        gradientStart: 0xFF0C4A6E,
        gradientEnd: 0xFF38BDF8,
        image: CityIntroImage(
          url:
              'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c1/Piran%2C_Slovenia%2C_Viewpoint.jpg/1280px-Piran%2C_Slovenia%2C_Viewpoint.jpg',
          credit: 'Etienne O. Dallaire · CC BY 4.0 · Wikimedia Commons',
        ),
      ),
      CityIntroCard(
        title: CityIntroText(de: 'Reich durch Salz', en: 'Rich From Salt'),
        body: CityIntroText(
          de: 'Der Name kommt vermutlich vom griechischen pyr, Feuer, nach einem Leuchtfeuer auf der Spitze. Reich wurde Piran mit Salz: In den flachen Becken von Sečovlje südlich der Stadt wird es seit dem Mittelalter aus Meerwasser gewonnen. Von 1283 bis 1797 gehörte die Stadt zu Venedig.',
          en: 'The name probably comes from the Greek pyr, fire, after a beacon on the point. Piran grew rich on salt, harvested from seawater in the shallow pans of Sečovlje south of town since the Middle Ages. From 1283 to 1797 the town belonged to Venice.',
        ),
        chapter: CityIntroText(de: 'Warum genau hier', en: 'Why Right Here'),
        number: '1 / 4',
        gradientStart: 0xFF1E3A8A,
        gradientEnd: 0xFF93C5FD,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Der Teufel spielt Geige',
          en: 'The Devil Plays the Violin',
        ),
        body: CityIntroText(
          de: 'Giuseppe Tartini wurde 1692 in Piran geboren und wurde einer der großen Geiger seiner Zeit. Seine berühmteste Sonate soll ihm im Traum der Teufel vorgespielt haben, daher heißt sie Teufelstrillersonate. Seine Statue steht seit 1896 auf dem Platz, der nach ihm benannt ist.',
          en: 'Giuseppe Tartini was born in Piran in 1692 and became one of the great violinists of his time. He claimed the devil played his most famous sonata to him in a dream, which is why it’s called the Devil’s Trill. His statue has stood on the square named after him since 1896.',
        ),
        chapter: CityIntroText(de: 'Wer sie geprägt hat', en: 'Who Shaped It'),
        number: '2 / 4',
        gradientStart: 0xFF581C87,
        gradientEnd: 0xFFA855F7,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Zwei Sprachen auf jedem Schild',
          en: 'Two Languages on Every Sign',
        ),
        body: CityIntroText(
          de: 'Straßenschilder, Speisekarten und Ämter sind hier zweisprachig, Slowenisch und Italienisch. Piran heißt auf Italienisch Pirano, und Italienisch ist an der Küste offizielle Amtssprache. Das ist kein Tourismus, sondern ein Erbe der venezianischen Jahrhunderte und der italienischen Minderheit, die hier lebt.',
          en: 'Street signs, menus and public offices here are bilingual, Slovenian and Italian. In Italian the town is Pirano, and Italian is an official language along this coast. That’s not for tourists. It’s a legacy of the Venetian centuries and of the Italian minority that still lives here.',
        ),
        chapter: CityIntroText(
          de: 'Was du heute merkst',
          en: 'What You’ll Notice Today',
        ),
        number: '3 / 4',
        gradientStart: 0xFF0F766E,
        gradientEnd: 0xFF5EEAD4,
      ),
      CityIntroCard(
        title: CityIntroText(
          de: 'Platz, Turm und Mauer',
          en: 'Square, Tower and Walls',
        ),
        body: CityIntroText(
          de: 'Der ovale Tartiniplatz war bis 1894 ein Hafenbecken, dann wurde er zugeschüttet. Oben auf dem Hügel steht die Georgskirche mit einem Glockenturm nach dem Vorbild von San Marco in Venedig. Von der Stadtmauer dahinter siehst du die ganze Halbinsel. Die Ballons führen dich hinauf.',
          en: 'The oval Tartini Square was an inner harbour until it was filled in in 1894. Up on the hill stands St George’s Church, its bell tower modelled on San Marco in Venice. From the town walls behind it you see the whole peninsula. The balloons will lead you up.',
        ),
        chapter: CityIntroText(
          de: 'Wo du es siehst',
          en: 'Where You’ll See It',
        ),
        number: '4 / 4',
        gradientStart: 0xFF1E3A5F,
        gradientEnd: 0xFF5B8DB8,
      ),
    ],
  ),
};
