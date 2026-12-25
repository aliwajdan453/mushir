abstract final class AppRoutePaths {
  static const home = '/';
  static const titlePattern = '/title/:type/:id';

  static String title(String type, int id) => '/title/$type/$id';
}
