
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> testSupabaseConnection() async {
  try {
    final data = await Supabase.instance.client
        .from('parking_areas')
        .select()
        .order('id');

    debugPrint('Supabase connection successful!');

    for (final area in data) {
      debugPrint(
        '${area['name']}: '
        '${area['available']} available spaces',
      );
    }
  } catch (error) {
    debugPrint('Supabase connection failed: $error');
  }
}
