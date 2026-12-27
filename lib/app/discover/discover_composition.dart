/// „Entdecken“, zusammengesetzt (E20): Bilder aus `city` und was die übrigen
/// Schalter auf der Seite erlauben.
library;

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/city/presentation/widgets/city_picture_credit.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';

/// Das mitgelieferte Stadtbild [pictureId] samt Nachweis, `null` ohne.
DiscoverPicture? discoverPictureOf(String pictureId) {
  final CityPicture? picture = cityPicturesById[pictureId];
  return picture == null
      ? null
      : (
          asset: picture.assetPath,
          credit: CityPictureCreditBadge(
            picture: picture,
            tint: CityPictureTint.none,
          ),
        );
}

/// Anlässe, die ohne ihren Schalter nicht erscheinen: die Rallye-Einladung und
/// „Damals und heute“ führten sonst ins Leere.
Set<NewsKind> blockedDiscoverNews(Set<NewFeature> on) => <NewsKind>{
  if (!on.isOn(NewFeature.rally)) NewsKind.rallyInvite,
  if (!on.isOn(NewFeature.thenAndNow)) NewsKind.thenAndNow,
};
