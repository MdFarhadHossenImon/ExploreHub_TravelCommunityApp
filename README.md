<div align="center">

<img src="assets/images/logo.png" alt="ExploreHub logo" width="110" />

# 🌍 ExploreHub: Travel Community App

**A social network for travelers combined with short travel videos, a trip planner and a one-stop travel marketplace, built in Flutter for phone, tablet, web and desktop.**

![Flutter](https://img.shields.io/badge/Flutter-3.27-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.4%2B-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Backend-Supabase-3ECF8E?logo=supabase&logoColor=white)
![Provider](https://img.shields.io/badge/State-Provider-7E57C2)
![OpenStreetMap](https://img.shields.io/badge/Maps-OpenStreetMap-7EBC6F?logo=openstreetmap&logoColor=white)
![Languages](https://img.shields.io/badge/Languages-English%20%7C%20বাংলা-FF7043)
![Deploy](https://img.shields.io/badge/Web-GitHub%20Pages-222?logo=github)

🌐 **Web app:** [mdfarhadhossenimon.github.io/ExploreHub_TravelCommunityApp](https://mdfarhadhossenimon.github.io/ExploreHub_TravelCommunityApp/)

</div>

---

## 📌 About

**ExploreHub** brings everything a traveler needs into one app: share journeys with friends, discover places through photos and reels, find travel buddies, plan trips day by day, and book transport and stays. It has a deep green and warm tan design, works in **English and Bangla**, keeps working **offline**, and adapts from a phone bottom bar to a three-column desktop layout.

## ✨ Features

### 👥 Social network
- 📰 **Journal-style home feed** with stories, reactions (long-press Like), comments, check-ins and trip posts
- 📖 **Stories** with a full-screen player, progress bars and auto-advance
- 🧑‍🤝‍🧑 **Travel buddies**: requests, suggestions and a buddy finder by destination
- 👀 **"Who's going"**: travelers heading to the same place on overlapping dates
- 💬 **Messenger**: 1:1 and group chats, realtime, with a split view on wide screens
- 🏘️ **Groups**: discover, create, join (public or private), discussion and members
- 🤝 **Meetups**: treks, city walks and hangouts hosted by travelers
- 🔔 **Notifications** that open the post, profile or group they're about
- 📌 **Pinned posts and Featured**: pin up to 3 posts or videos to the top of your profile, and group your best photos and videos into Instagram-style highlights
- 🔎 **Global search** across travelers, places, groups and posts

### 🎬 Discover
- 🌐 **Interactive 3D globe**: drag to spin, pinch to zoom, tap a place to fly there
- 🏞️ **Explore**: filter chips and big photo cards, with a swipeable gallery of traveler photos for each place
- 📍 **Tag any place** in a post: search ExploreHub's places or the whole map; new places go to an admin for review before they join Explore
- 📱 **Watch**: vertical 9:16 reels with tap to pause, double tap to skip 10 s, auto scroll and sharing to WhatsApp, Facebook and other apps
- 🎉 **Festivals and events** around the world, month by month

### 🧳 Plan and book
- 🗓️ **Trip planner** with a day-by-day itinerary timeline, invited buddies, budget and privacy
- 🤖 **AI trip planner**: choose a place, days and budget and get a full plan built from Wikidata, OpenStreetMap, Open-Meteo weather and live exchange rates
- 🛣️ **Step-by-step route** from your city to the destination (stop → leg → stop)
- 💸 **Shared expenses**, Splitwise style: who paid what and who owes whom
- ✈️ **Transport**: flights, trains and buses, with tickets and a QR block
- 🏨 **Stays**: real hotels, hostels and guest houses near a destination (OpenStreetMap), with a Booking.com price check
- 🧭 **Local guides** with a "Verified guide" badge

### 🛡️ Travel tools
- 🆘 **Live SOS**: share your live location with buddies, hold to alert them, then call local emergency services
- ☎️ **Safety**: emergency numbers by country and travel safety basics
- 🗣️ **Phrasebook**: useful phrases in the local language, with pronunciation and text-to-speech
- 🛂 **Travel passport**: map of visited countries, stamps, badges and "Year in travel"
- 🏅 **Traveler levels** earned from posting at real places
- 💱 **Prices shown in Taka (BDT)**, stored in USD so the app can go international

### 🤖 Waylo assistant
A built-in helper that answers questions about the app **for free and offline**, plus travel questions with **live weather, exchange rates and Wikivoyage / Wikipedia** data. With an `ANTHROPIC_API_KEY` secret on the server, it runs on Claude Haiku with these as tools.

### ⚙️ Under the hood
- 📶 **Offline mode**: saved places, trips, tickets and the last feed open without internet
- 📐 **Responsive**: bottom bar under 840 px; navigation rail, grids and side panels above
- 🗜️ **Video compression**: videos are made smaller (720p) before upload, in the phone app and in the browser, and get a still picture
- 💾 **Saved videos**: short videos are kept on the device, so watching one again downloads nothing
- 👁️ **Preview** of the photo or video before posting
- 🔐 **Email sign-up with a 6-digit code** and Google / Apple / Facebook sign-in
- 🗑️ **In-app account deletion**
- 📝 **Feedback form** stored in Supabase

## 🛠️ Tech Stack

| Layer | Technology |
|---|---|
| App | Flutter + Dart, `provider` |
| Backend | Supabase: Postgres with row level security, Auth, Storage, Realtime, Edge Functions (TypeScript) |
| Maps and location | `flutter_map` + `latlong2` (OpenStreetMap), `geolocator` |
| Media | `image_picker`, `video_player`, `video_compress`, `visibility_detector` |
| Offline | `shared_preferences`, `connectivity_plus` |
| Speech | `flutter_tts` |
| Fonts | Plus Jakarta Sans, Noto Sans Bengali (bundled) |
| Free data sources | Wikidata, OpenStreetMap Overpass, Open-Meteo, open.er-api.com, Wikivoyage |
| CI / CD | GitHub Actions → analyze, test, build web → GitHub Pages |

## 🔀 Two Ways to Run

| Mode | How | Data |
|---|---|---|
| 🧪 **Demo** | No keys passed | Built-in sample data, nothing is saved |
| 🟢 **Live** | Pass `SUPABASE_URL` and `SUPABASE_ANON_KEY` | Real accounts, posts, uploads and bookings |

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (CI uses 3.27.1)
- *(Live mode)* A [Supabase](https://supabase.com) project

### Run in demo mode

```bash
git clone https://github.com/MdFarhadHossenImon/ExploreHub_TravelCommunityApp.git
cd ExploreHub_TravelCommunityApp
flutter pub get
flutter run              # or: flutter run -d chrome
```

> Android and web folders are included. For iOS or desktop, generate them first with `flutter create . --org com.explorehub --project-name explorehub`.

### Run in live mode

1. In the Supabase SQL editor, run `supabase/schema.sql`, then `supabase/social.sql` (and optionally `seed.sql` and `photos_and_grants.sql`), then the other files in `supabase/`, ending with `place_requests.sql`, `feedback_photos.sql` and `profile_pins_featured.sql`.
2. Deploy the Edge Functions in `supabase/functions/` (`waylo`, `free-planner`, `ai-planner`).
3. Start the app with your project keys:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

### Offline web preview

```bash
flutter build web --web-renderer html --dart-define=PREVIEW=true
```
Uses bundled images and fonts and skips sign-in.

📘 Full backend setup and **Google Play / App Store** release steps are in [BACKEND_AND_RELEASE.md](BACKEND_AND_RELEASE.md).

## 📂 Project Structure

```text
lib/
├── main.dart
├── core/        # theme, responsive breakpoints, i18n (English/Bangla), currency, levels, env
├── data/        # Supabase backend, models, social models, offline cache, route planner, live share
├── state/       # AppState and SocialState (provider)
├── screens/     # 35 screen files: feed, explore, watch, trips, messages, groups, passport, SOS, Waylo…
└── widgets/     # globe, feed video, route plan, "who's going", offline banner, shared UI
supabase/
├── schema.sql, social.sql, seed.sql, photos_and_grants.sql
└── functions/   # waylo, free-planner, ai-planner (Edge Functions)
assets/          # world + Bangladesh geo data, phrasebook, Waylo guide, fonts, demo images
tool/            # Python scripts that build the geo and guide JSON files
test/            # widget, offline and image URL tests
.github/workflows/deploy-web.yml   # build + deploy to GitHub Pages
```

## 🧪 Tests

```bash
flutter analyze
flutter test
```

## 🗺️ Roadmap

- [ ] Push notifications (Firebase Cloud Messaging + Edge Function)
- [ ] Real payments (Stripe, SSLCommerz or bKash)
- [ ] Live flight, train, bus and hotel inventory
- [ ] Real QR tickets with `qr_flutter`
- [ ] Content moderation and reporting tools

## 👨‍💻 Author

**Md Farhad Hossen Imon**: [GitHub](https://github.com/MdFarhadHossenImon) · [LinkedIn](https://www.linkedin.com/in/md-farhad-hossen-imon-403a25259/)

<div align="center">

✈️ Happy travels! ⭐ Star the repo if you like ExploreHub.

</div>
