import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/catalog_api.dart';

/// Web catalog write: the browser owns cookies, Origin and Referer, so keep
/// the existing CookieRequest form post. Its status code is not exposed.
Future<CatalogReply> sendCatalogWrite(
  CookieRequest request,
  CatalogWrite write,
) async => (
  status: null,
  data: await request.post(write.uri.toString(), write.fields),
);
