import 'package:punchit_app/models/models.dart';

/// The size older tests mean: Medium for Small/Medium/Large (the old single pizza price),
/// otherwise the first size (Regular fries and drinks keep their old price).
extension DefaultTestSize on MenuItem {
  ItemSize? get defaultSize => sizes.isEmpty ? null : (sizes.length == 3 ? sizes[1] : sizes.first);
}
