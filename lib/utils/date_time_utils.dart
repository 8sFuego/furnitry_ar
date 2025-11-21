import 'package:intl/intl.dart';

class DateTimeUtils {
  // Convert UTC datetime string to Philippine time (PHT, UTC+8)
  static String formatToPhilippineTime(String? dateTimeString, {String format = 'MMM dd, yyyy • hh:mm a'}) {
    if (dateTimeString == null || dateTimeString.isEmpty) return 'N/A';
    
    try {
      // Parse the datetime string - Supabase stores timestamps in ISO 8601 format with timezone
      DateTime parsedDateTime;
      
      // Check if the string ends with 'Z' (UTC indicator)
      if (dateTimeString.endsWith('Z')) {
        // Explicitly UTC
        parsedDateTime = DateTime.parse(dateTimeString);
      } else if (dateTimeString.contains('+') || (dateTimeString.contains('-') && dateTimeString.length > 19)) {
        // Has timezone offset
        parsedDateTime = DateTime.parse(dateTimeString);
      } else {
        // No timezone indicator - assume UTC (Supabase stores in UTC)
        parsedDateTime = DateTime.parse(dateTimeString + 'Z');
      }
      
      // Ensure we're working with UTC
      final utcDateTime = parsedDateTime.isUtc ? parsedDateTime : parsedDateTime.toUtc();
      
      // Convert to Philippine time (UTC+8)
      final philippineTime = utcDateTime.add(const Duration(hours: 8));
      
      // Format the datetime
      return DateFormat(format).format(philippineTime);
    } catch (e) {
      // If parsing fails, return original string
      return dateTimeString;
    }
  }

  // Convert DateTime to Philippine time string
  static String formatDateTimeToPhilippineTime(DateTime dateTime, {String format = 'MMM dd, yyyy • hh:mm a'}) {
    // Ensure we're working with UTC
    final utcDateTime = dateTime.isUtc ? dateTime : dateTime.toUtc();
    // Convert to Philippine time (UTC+8)
    final philippineTime = utcDateTime.add(const Duration(hours: 8));
    return DateFormat(format).format(philippineTime);
  }
}

