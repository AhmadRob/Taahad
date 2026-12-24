/// Verse-by-verse reciters on EveryAyah (free). Folder names as published.
class Reciter {
  final String folder, ar, en;
  const Reciter(this.folder, this.ar, this.en);
}

const reciters = [
  Reciter('Alafasy_128kbps', 'مشاري العفاسي', 'Mishary Alafasy'),
  Reciter('Husary_128kbps', 'محمود خليل الحصري', 'Mahmoud Khalil Al-Husary'),
  Reciter('Minshawy_Murattal_128kbps', 'محمد صديق المنشاوي', 'Muhammad Siddiq Al-Minshawi'),
  Reciter('Abdul_Basit_Murattal_192kbps', 'عبد الباسط عبد الصمد', 'Abdul Basit Abdus Samad'),
  Reciter('MaherAlMuaiqly128kbps', 'ماهر المعيقلي', 'Maher Al-Muaiqly'),
  Reciter('Abdurrahmaan_As-Sudais_192kbps', 'عبد الرحمن السديس', 'Abdurrahman As-Sudais'),
  Reciter('Yasser_Ad-Dussary_128kbps', 'ياسر الدوسري', 'Yasser Ad-Dussary'),
  Reciter('Nasser_Alqatami_128kbps', 'ناصر القطامي', 'Nasser Al-Qatami'),
];

Reciter reciterOf(String folder) =>
    reciters.firstWhere((r) => r.folder == folder, orElse: () => reciters.first);
