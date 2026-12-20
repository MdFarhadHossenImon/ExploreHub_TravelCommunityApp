// Waylo's on-device brain: understands what a travel question asks (route, season, budget,
// stay, plan, ideas), remembers the place you were talking about, and suggests places.
// It runs on the phone, so it works offline and when the online AI is off.
import 'currency.dart';
import '../data/models.dart';

enum WIntent { greet, thanks, who, emergency, weather, money, recommend, route, season, budget, stay, plan, about }

bool _any(String q, List<String> words) => words.any(q.contains);

/// Words in Bangla script or common Banglish words mean the answer should be in Bangla.
bool wantsBangla(String q) =>
    RegExp('[\u0980-\u09FF]').hasMatch(q) ||
    RegExp(r'\b(ki|kivabe|kibhabe|kemne|kemon|koto|kothay|kokhon|jabo|jaite|jete|ghurte|ache|acho|achen|valo|bhalo|din|taka|khoroch|khorch|thakbo|bolo|bolen|dorkar|lagbe|amar|ami|tumi|apni|kon|jaiga|jayga)\b')
        .hasMatch(q.toLowerCase());

/// What the question asks for, most specific first.
Set<WIntent> intents(String text) {
  final q = ' ${text.toLowerCase().trim()} ';
  final out = <WIntent>{};
  if (RegExp(r'^\s*(hi+|hello|hey|salam|assalamu ?alaikum|as-?salamu|good (morning|evening|afternoon)|হাই|হ্যালো|আসসালামু|সালাম)\b').hasMatch(q) ||
      _any(q, ['how are you', 'kemon acho', 'kemon achen', 'kmn acho', 'কেমন আছ', 'কেমন আছেন'])) {
    out.add(WIntent.greet);
  }
  if (_any(q, ['thank', 'thanks', 'thx', 'dhonnobad', 'dhonnobaad', 'ধন্যবাদ', 'shukriya', ' tnx'])) out.add(WIntent.thanks);
  if (_any(q, ['who are you', 'what can you do', 'tumi ke', 'apni ke', 'tomar kaj', 'ki korte paro', 'তুমি কে', 'আপনি কে', 'কী করতে পারো', 'কি করতে পারো'])) out.add(WIntent.who);
  if (_any(q, ['emergency', 'danger', 'accident', 'injured', 'attack', 'harass', 'bipod', 'bipode', 'বিপদ', 'জরুরি', 'দুর্ঘটনা', 'বাঁচাও', 'হয়রানি'])) {
    out.add(WIntent.emergency);
  }
  if (RegExp(r'\b(weather|temperature|forecast|rain\w*|abohawa|brishti|tapmatra)\b|আবহাওয়া|বৃষ্টি|তাপমাত্রা').hasMatch(q)) out.add(WIntent.weather);
  if (RegExp(r'\b(exchange|convert|currency|dollars?|usd|euros?|rupees?|riyals?|ringgit|baht|rate)\b|ডলার|রেট|মুদ্রা|ইউরো|রুপি|রিয়াল').hasMatch(q)) out.add(WIntent.money);
  if (_any(q, [
    'suggest', 'recommend', 'where should i go', 'where to go', 'where can i go', 'places to visit', 'best places', 'places for', 'ideas',
    'kothay jabo', 'kothay ghurte', 'kothai jabo', 'kothai ghurte', 'kothay ghura', 'kon jaygay', 'kon jaigay', 'kon jaiga', 'ghurar jaiga', 'ghurar jayga',
    'কোথায় যাব', 'কোথায় ঘুরতে', 'কোথায় ঘুর', 'সাজেস্ট', 'ঘোরার জায়গা', 'ঘুরার জায়গা', 'কোন জায়গা'
  ])) {
    out.add(WIntent.recommend);
  } else if (RegExp(r'\b(kothay|kothai|where|kon)\b|কোথায়|কোন').hasMatch(q) && RegExp(r'\b(jabo|jai|ghurbo|ghurte|go|visit|travel)\b|যাব|ঘুর').hasMatch(q) && !_any(q, ['how to', 'kivabe', 'kibhabe', 'কীভাবে', 'কিভাবে'])) {
    out.add(WIntent.recommend);
  }
  if (_any(q, [
    'how to get', 'how do i get', 'how can i get', 'how to go', 'how to reach', 'reach ', 'route', 'way to', 'getting there', 'transport',
    'kivabe jabo', 'kibhabe jabo', 'kivabe jaoa', 'kivabe jawa', 'kemne jabo', 'kemone jabo', 'kivabe jete', 'jete hobe', 'jaoar', 'rasta',
    'কীভাবে যাব', 'কিভাবে যাব', 'কীভাবে যাওয়া', 'কিভাবে যাওয়া', 'কেমনে যাব', 'যাওয়ার উপায়', 'রাস্তা', 'যাতায়াত'
  ])) {
    out.add(WIntent.route);
  }
  if (_any(q, ['best time', 'when to', 'when should', 'season', 'which month', 'kokhon', 'kobe jabo', 'kon mash', 'kon somoy', 'kon shomoy', 'কখন', 'কোন সময়', 'কোন মাস', 'সিজন', 'মৌসুম'])) {
    out.add(WIntent.season);
  }
  if (_any(q, ['budget', 'cost', 'how much', 'price', 'expensive', 'cheap', 'koto taka', 'koto khoroch', 'khoroch', 'khorch', 'koto lagbe', 'কত টাকা', 'খরচ', 'বাজেট', 'কত লাগবে'])) {
    out.add(WIntent.budget);
  }
  if (_any(q, ['hotel', 'resort', 'stay', 'room', 'cottage', 'thakbo', 'thakar', 'thakte', 'হোটেল', 'রিসোর্ট', 'থাকব', 'থাকার', 'কটেজ'])) out.add(WIntent.stay);
  if (RegExp(r'\b(plan|itinerary|schedule)\b|\d+\s*(days?|din|দিন)|প্ল্যান|পরিকল্পনা|[০-৯]+\s*দিন').hasMatch(q)) out.add(WIntent.plan);
  if (_any(q, ['what is', 'tell me about', 'about ', 'what to see', 'things to do', 'ki ache', 'ki ki ache', 'dekhar', 'ki dekhbo', 'কী আছে', 'দেখার', 'সম্পর্কে', 'কী দেখব'])) {
    out.add(WIntent.about);
  }
  return out;
}

const _bnPlaces = {
  'সিলেট': 'sylhet', 'ঢাকা': 'dhaka', 'চট্টগ্রাম': 'chittagong', 'কক্সবাজার': "cox's bazar", 'কক্স বাজার': "cox's bazar", 'সাজেক': 'sajek',
  'বান্দরবান': 'bandarban', 'রাঙ্গামাটি': 'rangamati', 'রাঙামাটি': 'rangamati', 'খাগড়াছড়ি': 'khagrachari', 'শ্রীমঙ্গল': 'sreemangal', 'কুয়াকাটা': 'kuakata',
  'সুন্দরবন': 'sundarbans', 'সেন্টমার্টিন': 'saint martin', 'সেন্ট মার্টিন': 'saint martin', 'জাফলং': 'jaflong', 'রাতারগুল': 'ratargul', 'টাঙ্গুয়ার': 'tanguar',
  'নেপাল': 'nepal', 'কাঠমান্ডু': 'kathmandu', 'দার্জিলিং': 'darjeeling', 'কলকাতা': 'kolkata', 'ভুটান': 'bhutan', 'মালদ্বীপ': 'maldives', 'ব্যাংকক': 'bangkok',
  'থাইল্যান্ড': 'thailand', 'দুবাই': 'dubai', 'সিঙ্গাপুর': 'singapore', 'মালয়েশিয়া': 'malaysia', 'কাশ্মীর': 'kashmir', 'ভারত': 'india', 'বাংলাদেশ': 'bangladesh',
  'পাহাড়পুর': 'paharpur', 'নীলগিরি': 'nilgiri', 'নাফাখুম': 'nafakhum', 'বিছনাকান্দি': 'bisnakandi', 'মহাস্থানগড়': 'mahasthangarh', 'পতেঙ্গা': 'patenga',
};

// Banglish spellings people type for places.
const _banglishPlaces = {'cox bazar': "cox's bazar", 'coxs bazar': "cox's bazar", 'coxbazar': "cox's bazar", 'saint martins': 'saint martin', 'st martin': 'saint martin', 'srimongol': 'sreemangal', 'srimangal': 'sreemangal', 'sajek valley': 'sajek'};

String _norm(String q) {
  var s = q.toLowerCase();
  _bnPlaces.forEach((b, e) => s = s.replaceAll(b, ' $e '));
  _banglishPlaces.forEach((b, e) => s = s.replaceAll(b, e));
  return s;
}

/// The place a question names: the full name first, then a distinctive word of it
/// ("sajek" finds "Sajek Valley"); the most popular wins a tie.
Place? findPlace(String q, List<Place> all) {
  final s = _norm(q);
  final words = s.split(RegExp(r"[^a-z0-9'\u0980-\u09FF]+")).where((w) => w.length > 3).toSet();
  const common = {
    'valley', 'beach', 'island', 'islands', 'lake', 'city', 'national', 'park', 'falls', 'waterfall', 'hill', 'hills', 'temple', 'mosque', 'fort', 'palace',
    'river', 'garden', 'gardens', 'museum', 'saint', 'great', 'grand', 'blue', 'golden', 'royal', 'north', 'south', 'east', 'west', 'central', 'little',
    'white', 'black', 'green', 'tower', 'bridge', 'port', 'point', 'rock', 'cave', 'caves', 'gate', 'square', 'market', 'street', 'road', 'place', 'house',
    'castle', 'church', 'cathedral', 'wall', 'mount', 'peak', 'glacier', 'desert', 'springs', 'water', 'canyon', 'forest', 'reserve', 'sanctuary', 'tomb',
    'there', 'where', 'when', 'what', 'this', 'week', 'much', 'cost', 'time', 'best', 'will', 'visit', 'have', 'from', 'with', 'weather', 'trip', 'plan',
  };
  Place? best;
  var bestScore = 0;
  for (final p in all) {
    final n = p.name.toLowerCase();
    var score = 0;
    if (n.length > 3 && RegExp('(^|[^a-z])${RegExp.escape(n)}([^a-z]|\$)').hasMatch(s)) {
      score = 100 + n.length;
    } else {
      for (final w in n.split(RegExp(r"[^a-z0-9']+"))) {
        if (w.length > 3 && !common.contains(w) && words.contains(w)) score += 10;
      }
    }
    if (score == 0) continue;
    score = score * 1000 + (p.popularity ?? 0).clamp(0, 999);
    if (score > bestScore) {
      bestScore = score;
      best = p;
    }
  }
  return best;
}

/// The latest place named in the conversation (newest message first).
Place? lastPlace(List<String> newestFirst, List<Place> all) {
  for (final m in newestFirst.take(8)) {
    final ids = RegExp(r'\[\[(?:place|plan):([a-z0-9_\-]+)\]\]').allMatches(m).map((x) => x.group(1)).toList();
    for (final id in ids) {
      final p = all.where((p) => p.id == id).firstOrNull;
      if (p != null) return p;
    }
    final p = findPlace(m, all);
    if (p != null) return p;
  }
  return null;
}

const _months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
const _bnMonths = {
  'জানুয়ারি': 1, 'ফেব্রুয়ারি': 2, 'মার্চ': 3, 'এপ্রিল': 4, 'মে ': 5, 'জুন': 6, 'জুলাই': 7, 'আগস্ট': 8, 'সেপ্টেম্বর': 9, 'অক্টোবর': 10, 'নভেম্বর': 11, 'ডিসেম্বর': 12,
  'january': 1, 'february': 2, 'march': 3, 'april': 4, 'june': 6, 'july': 7, 'august': 8, 'september': 9, 'october': 10, 'november': 11, 'december': 12,
};

/// Months (1–12) covered by a season like "October to April" or "March to May, October to November".
Set<int> seasonMonths(String season) {
  final out = <int>{};
  int? m(String w) {
    final i = _months.indexOf(w.trim().toLowerCase().padRight(3).substring(0, 3));
    return i < 0 ? null : i + 1;
  }

  for (final part in season.split(RegExp(r'[,;/]| and '))) {
    final r = part.split(RegExp(r'\s+(?:to|-|–)\s+|\s*[–-]\s*'));
    final a = r.isEmpty ? null : m(r.first.trim().split(' ').last);
    final b = r.length > 1 ? m(r[1].trim().split(' ').first) : a;
    if (a == null || b == null) continue;
    var x = a;
    for (var i = 0; i < 12; i++) {
      out.add(x);
      if (x == b) break;
      x = x % 12 + 1;
    }
  }
  return out;
}

/// A month the question names ("in December", "ডিসেম্বরে"), or this month for "now".
int? monthIn(String text, DateTime now) {
  final q = ' ${text.toLowerCase()} ';
  for (final e in _bnMonths.entries) {
    if (q.contains(e.key)) return e.value;
  }
  for (var i = 0; i < 12; i++) {
    if (RegExp('\\b${_months[i]}\\b').hasMatch(q)) return i + 1;
  }
  if (_any(q, ['now', 'this month', 'ekhon', 'ei mash', 'ei mase', 'এখন', 'এই মাস', 'শীতে', 'winter', 'shite', 'sheete'])) {
    if (_any(q, ['শীতে', 'winter', 'shite', 'sheete'])) return 12;
    return now.month;
  }
  return null;
}

/// The kind of place a question wants.
String? categoryIn(String text) {
  final q = text.toLowerCase();
  if (_any(q, ['beach', 'sea', 'ocean', 'island', 'somudro', 'shomudro', 'soikot', 'সমুদ্র', 'সৈকত', 'দ্বীপ', 'বিচ'])) return 'Beach';
  if (_any(q, ['mountain', 'hill', 'trek', 'pahar', 'pahar', 'পাহাড়', 'ট্রেক'])) return 'Mountains';
  if (_any(q, ['lake', 'haor', 'hawor', 'river', 'nodi', 'লেক', 'হাওর', 'নদী'])) return 'Lakes';
  if (_any(q, ['history', 'heritage', 'historic', 'old ', 'itihash', 'oitihashik', 'ইতিহাস', 'ঐতিহাসিক', 'প্রত্নতত্ত্ব'])) return 'Heritage';
  if (_any(q, ['nature', 'forest', 'jungle', 'waterfall', 'tea garden', 'jhorna', 'bon ', 'প্রকৃতি', 'বন', 'জঙ্গল', 'ঝর্ণা', 'ঝরনা', 'চা বাগান'])) return 'Nature';
  if (_any(q, ['city', 'shopping', 'shohor', 'শহর', 'শপিং'])) return 'City';
  if (_any(q, ['camp', 'camping', 'tent', 'ক্যাম্প'])) return 'Camp';
  return null;
}

/// Places to suggest for a question like "beach in December on a low budget".
List<Place> recommend(String text, List<Place> all, {DateTime? now, bool bn = false, bool anyCountry = false}) {
  final q = _norm(text);
  final cat = categoryIn(text);
  final month = monthIn(text, now ?? DateTime.now());
  final cheap = _any(q, ['cheap', 'low budget', 'budget', 'kom', 'sosta', 'shosta', 'কম', 'সস্তা']);
  final countries = {for (final p in all) p.country.toLowerCase()};
  String? country = anyCountry ? null : countries.where((c) => c.length > 3 && RegExp('(^|[^a-z])${RegExp.escape(c)}([^a-z]|\$)').hasMatch(q)).firstOrNull;
  if (!anyCountry && country == null && (bn || _any(q, ['deshe', 'desh e', 'দেশে', 'bangladesh', 'bd ']))) {
    if (!_any(q, ['abroad', 'bidesh', 'বিদেশ', 'outside'])) country = 'bangladesh';
  }
  var list = all.where((p) => (cat == null || p.category == cat) && (country == null || p.country.toLowerCase() == country)).toList();
  if (month != null) {
    final inSeason = list.where((p) => seasonMonths(p.season).contains(month)).toList();
    if (inSeason.isNotEmpty) list = inSeason;
  }
  if (list.isEmpty && country != null) {
    return recommend(text, all, now: now, anyCountry: true);
  }
  list.sort((a, b) {
    if (cheap) {
      final c = (a.budgetLow ?? 999).compareTo(b.budgetLow ?? 999);
      if (c != 0) return c;
    }
    return (b.popularity ?? 0).compareTo(a.popularity ?? 0);
  });
  return list.take(5).toList();
}

const _bnMonthNames = ['জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'];
const _enMonthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/// Waylo's reply for a place, focused on what was asked, with follow-up questions as [[ask:…]] chips.
String placeAnswer(Place p, Set<WIntent> want, bool bn) {
  String t(String en, String b) => bn ? b : en;
  final budget = p.budgetLow != null ? '${moneyApprox(p.budgetLow!)}–${moneyApprox(p.budgetHigh ?? p.budgetLow! * 3)}' : null;
  final route = bn
      ? '${p.hub} থেকে ${p.lastDetail}${p.lastDuration.isEmpty ? '' : ' (${p.lastDuration})'}'
      : 'From ${p.hub}: ${p.lastDetail}${p.lastDuration.isEmpty ? '' : ' (${p.lastDuration})'}';
  final lines = <String>[];
  final focus = want.intersection({WIntent.route, WIntent.season, WIntent.budget, WIntent.stay, WIntent.plan});
  if (focus.isEmpty) {
    lines
      ..add('${p.name}, ${p.where}')
      ..add(p.about)
      ..add('')
      ..add('${t('Best season', 'ঘোরার সেরা সময়')}: ${p.season}')
      ..add('${t('Getting there', 'কীভাবে যাবেন')}: $route');
    if (budget != null) lines.add('${t('Daily budget', 'দৈনিক খরচ')}: ${t('about', 'প্রায়')} $budget');
  } else {
    lines.add('${p.name}, ${p.where}');
    if (focus.contains(WIntent.route)) {
      lines.add('${t('Getting there', 'কীভাবে যাবেন')}: $route');
      lines.add(t('Tip: book bus or train seats a few days early on holidays. You can book in the app.', 'টিপস: ছুটির সময় কয়েকদিন আগে বাস বা ট্রেনের টিকিট কেটে রাখুন। অ্যাপেই বুক করা যায়।'));
    }
    if (focus.contains(WIntent.season)) {
      final months = seasonMonths(p.season);
      final now = DateTime.now().month;
      lines.add('${t('Best season', 'ঘোরার সেরা সময়')}: ${p.season}');
      if (months.isNotEmpty) {
        lines.add(months.contains(now)
            ? t('Good news: ${_enMonthNames[now - 1]} is in season.', 'ভালো খবর: ${_bnMonthNames[now - 1]} মাস ঘোরার সময়ের মধ্যেই।')
            : t('${_enMonthNames[now - 1]} is off season, so expect fewer crowds but check the weather.', '${_bnMonthNames[now - 1]} মাস অফ-সিজন, ভিড় কম থাকবে কিন্তু আবহাওয়া দেখে যাবেন।'));
      }
    }
    if (focus.contains(WIntent.budget)) {
      lines.add(budget == null
          ? t('Daily budget: not known yet for this place.', 'দৈনিক খরচ: এই জায়গার খরচের তথ্য এখনও নেই।')
          : '${t('Daily budget', 'দৈনিক খরচ')}: ${t('about', 'প্রায়')} $budget ${t('per person (stay, food, local transport)', 'জনপ্রতি (থাকা, খাওয়া, লোকাল যাতায়াত)')}');
      if (budget != null) lines.add(t('Plus the trip there and back. The trip planner adds it all up for you.', 'সাথে যাওয়া-আসার ভাড়া। ট্রিপ প্ল্যানার সব হিসাব করে দেবে।'));
    }
    if (focus.contains(WIntent.stay)) {
      lines.add(t('Hotels and resorts: search and book them in Bookings. Reviews from travelers are shown there.', 'হোটেল আর রিসোর্ট: Bookings-এ খুঁজে বুক করতে পারবেন, ট্রাভেলারদের রিভিউও সেখানে আছে।'));
    }
    if (focus.contains(WIntent.plan)) {
      lines.add(t('The trip planner makes a free day-by-day plan for ${p.name} with weather and costs.', 'ট্রিপ প্ল্যানার ${p.name}-এর জন্য আবহাওয়া আর খরচসহ দিনভিত্তিক ফ্রি প্ল্যান বানিয়ে দেবে।'));
    }
  }
  lines.add('[[place:${p.id}]]');
  if (focus.contains(WIntent.stay)) lines.add('[[open:bookings]]');
  lines.add('[[plan:${p.id}]]');
  // Follow-ups for what was not asked yet.
  final asks = <String>[
    if (!focus.contains(WIntent.route)) t('How do I get there?', 'কীভাবে যাব?'),
    if (!focus.contains(WIntent.budget)) t('How much will it cost?', 'খরচ কত হবে?'),
    t('Weather there this week?', 'এই সপ্তাহে ওখানের আবহাওয়া?'),
    if (!focus.contains(WIntent.season)) t('When is the best time?', 'কখন যাওয়া ভালো?'),
    if (!focus.contains(WIntent.stay)) t('Where can I stay?', 'কোথায় থাকব?'),
  ];
  for (final a in asks.take(3)) {
    lines.add('[[ask:$a]]');
  }
  return lines.join('\n');
}

/// A short list of places to visit, as an answer.
String recommendAnswer(String q, List<Place> list, bool bn, {DateTime? now}) {
  String t(String en, String b) => bn ? b : en;
  if (list.isEmpty) {
    return t('I could not find places for that. Try "beach in December" or "hills in Bangladesh".', 'এমন জায়গা পেলাম না। লিখে দেখুন "ডিসেম্বরে সমুদ্র" বা "বাংলাদেশে পাহাড়"।');
  }
  final month = monthIn(q, now ?? DateTime.now());
  final head = month == null
      ? t('Here are some places you may like:', 'এই জায়গাগুলো ভালো লাগতে পারে:')
      : t('Good places for ${_enMonthNames[month - 1]}:', '${_bnMonthNames[month - 1]} মাসে যাওয়ার মতো জায়গা:');
  final lines = [head];
  for (final p in list) {
    final b = p.budgetLow != null ? ' · ${t('from', 'দৈনিক')} ${moneyApprox(p.budgetLow!)}${t('/day', '')}' : '';
    lines.add('• ${p.name} (${p.where}) · ${p.season}$b');
  }
  for (final p in list.take(3)) {
    lines.add('[[place:${p.id}]]');
  }
  lines.add('[[ask:${t('How do I get to ${list.first.name}?', '${list.first.name} কীভাবে যাব?')}]]');
  lines.add('[[ask:${t('Cheaper places?', 'আরো কম খরচের জায়গা?')}]]');
  return lines.join('\n');
}

/// Replies that need no data: hello, thanks, who are you, emergency.
String? smallTalk(Set<WIntent> want, bool bn, String name) {
  String t(String en, String b) => bn ? b : en;
  if (want.contains(WIntent.emergency)) {
    return '${t('If you are in danger, call the local emergency number now (999 in Bangladesh). Then hold the SOS button: your buddies get your location.', 'বিপদে থাকলে এখনই জরুরি নম্বরে কল করুন (বাংলাদেশে ৯৯৯)। তারপর SOS বাটন চেপে ধরুন: আপনার বাডিরা আপনার লোকেশনসহ সতর্কবার্তা পাবে।')}\n[[open:sos]]\n[[open:safety]]';
  }
  if (want.contains(WIntent.who)) {
    return '${t("I'm Waylo, your travel buddy in ExploreHub. I can:", 'আমি Waylo, ExploreHub-এ আপনার ট্রাভেল বাডি। আমি পারি:')}\n'
        '• ${t('suggest places for your month, budget and taste', 'মাস, বাজেট আর পছন্দ অনুযায়ী জায়গা সাজেস্ট করতে')}\n'
        '• ${t('tell you how to get there, the best season and the cost', 'কীভাবে যাবেন, কখন যাবেন আর খরচ কত বলতে')}\n'
        '• ${t("give this week's weather and today's dollar rate", 'এই সপ্তাহের আবহাওয়া আর আজকের ডলার রেট দিতে')}\n'
        '• ${t('help you use the app: posts, trips, bookings, SOS', 'অ্যাপ চালাতে সাহায্য করতে: পোস্ট, ট্রিপ, বুকিং, SOS')}\n'
        '[[ask:${t('Suggest a beach for December', 'ডিসেম্বরে কোন সমুদ্রে যাব?')}]]\n[[ask:${t('How do I get to Sajek Valley?', 'সাজেক কীভাবে যাব?')}]]';
  }
  if (want.contains(WIntent.thanks)) {
    return '${t('Happy to help! Have a great trip.', 'আপনাকেও ধন্যবাদ! ট্রিপ দারুণ কাটুক।')}\n[[ask:${t('Suggest a place to visit', 'কোথায় ঘুরতে যাব?')}]]';
  }
  if (want.contains(WIntent.greet)) {
    final first = name.trim().split(' ').first;
    return '${t('Hi${first.isEmpty ? '' : ' $first'}! Where are you thinking of going? Ask me about a place, the weather, costs, or how to use ExploreHub.', 'হাই${first.isEmpty ? '' : ' $first'}! কোথায় ঘুরতে যাওয়ার কথা ভাবছেন? কোনো জায়গা, আবহাওয়া, খরচ বা অ্যাপ নিয়ে জিজ্ঞেস করুন।')}\n'
        '[[ask:${t('Suggest a place for this month', 'এই মাসে কোথায় যাব?')}]]\n[[ask:${t('Weather in Sylhet this week?', 'সিলেটের আবহাওয়া কেমন?')}]]';
  }
  return null;
}
