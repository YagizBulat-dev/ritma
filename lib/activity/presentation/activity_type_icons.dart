import 'package:flutter/material.dart';

import '../data/models/activity_type.dart';

/// [ActivityType] için Material ikonu eşlemesi.
///
/// UI içinde birden çok yerde (kayıt ekranı, aktivite listesi, ana sayfa,
/// metrikler) kullanıldığı için tek kaynakta toplanır.
IconData activityTypeIcon(ActivityType type) => switch (type) {
  ActivityType.run => Icons.directions_run,
  ActivityType.walk => Icons.directions_walk,
  ActivityType.bike => Icons.directions_bike,
};
