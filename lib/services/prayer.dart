import 'package:adhan/adhan.dart';

/// A city for prayer times (no location permission needed).
class PrayerCity {
  final String ar, en;
  final double lat, lng;
  final bool saudi;
  const PrayerCity(this.ar, this.en, this.lat, this.lng, {this.saudi = true});
}

const prayerCities = [
  PrayerCity('مكة المكرمة', 'Makkah', 21.4225, 39.8262),
  PrayerCity('المدينة المنورة', 'Madinah', 24.4672, 39.6111),
  PrayerCity('الرياض', 'Riyadh', 24.7136, 46.6753),
  PrayerCity('جدة', 'Jeddah', 21.5433, 39.1728),
  PrayerCity('الدمام', 'Dammam', 26.4207, 50.0888),
  PrayerCity('الخبر', 'Al Khobar', 26.2172, 50.1971),
  PrayerCity('الظهران', 'Dhahran', 26.2361, 50.0393),
  PrayerCity('الأحساء', 'Al Ahsa', 25.3830, 49.5864),
  PrayerCity('الطائف', 'Taif', 21.2703, 40.4158),
  PrayerCity('أبها', 'Abha', 18.2164, 42.5053),
  PrayerCity('تبوك', 'Tabuk', 28.3835, 36.5662),
  PrayerCity('بريدة', 'Buraydah', 26.3260, 43.9750),
  PrayerCity('عمّان', 'Amman', 31.9539, 35.9106, saudi: false),
  PrayerCity('إربد', 'Irbid', 32.5556, 35.8500, saudi: false),
];

enum Prayer { fajr, dhuhr, asr, maghrib, isha }

/// Prayer times for a day, calculated on the phone: Umm al-Qura in Saudi
/// Arabia, Muslim World League elsewhere.
Map<Prayer, DateTime> prayerTimesFor(PrayerCity city, DateTime day) {
  final params = (city.saudi
          ? CalculationMethod.umm_al_qura
          : CalculationMethod.muslim_world_league)
      .getParameters();
  final t = PrayerTimes(
      Coordinates(city.lat, city.lng), DateComponents.from(day), params);
  return {
    Prayer.fajr: t.fajr.toLocal(),
    Prayer.dhuhr: t.dhuhr.toLocal(),
    Prayer.asr: t.asr.toLocal(),
    Prayer.maghrib: t.maghrib.toLocal(),
    Prayer.isha: t.isha.toLocal(),
  };
}

/// The next prayer from [now] (today, or tomorrow's Fajr).
(Prayer, DateTime) nextPrayer(PrayerCity city, DateTime now) {
  for (final e in prayerTimesFor(city, now).entries) {
    if (e.value.isAfter(now)) return (e.key, e.value);
  }
  final tomorrow = now.add(const Duration(days: 1));
  return (Prayer.fajr, prayerTimesFor(city, tomorrow)[Prayer.fajr]!);
}
