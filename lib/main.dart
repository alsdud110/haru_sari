import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'config.dart';
import 'data/admob_ads.dart';
import 'data/app_update.dart';
import 'data/dev_gift_remote.dart';
import 'data/home_widgets.dart';
import 'data/kakao_share.dart';
import 'ui/friends/dev_kakao_preview.dart';
import 'data/reminders.dart';
import 'data/store.dart';
import 'data/supabase_auth.dart';
import 'data/supabase_remote.dart';
import 'room/manifest.dart';
import 'ui/licenses.dart';
import 'ui/routine_icon.dart';

const _devGifts = bool.fromEnvironment('DEV_GIFTS');
const _devRich = bool.fromEnvironment('DEV_RICH');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ko_KR');
  registerFontLicenses();
  await Supabase.initialize(url: SupabaseConfig.url, publishableKey: SupabaseConfig.publishableKey);
  final kv = PrefsKeyValue(await SharedPreferences.getInstance());
  final manifest = await PixelManifest.load();
  final kakao = await KakaoInvites.init();
  await HomeWidget.setAppGroupId(HomeWidgets.appGroup);
  // 개발 빌드: 카카오톡이 없는 기기에서도 카톡 공유 흐름을 그려서 볼 수 있게 (출시 빌드에는 없음)
  final FriendInvites? invites = kDebugMode ? DevKakaoInvites(kakao) : kakao;
  // 개발 빌드: --dart-define=FAKE_NOW=2026-12-10T09:00 이면 그 시각부터 흐르는 것처럼 (크리스마스 기간 확인용. 출시 빌드에는 없음)
  const fakeNow = String.fromEnvironment('FAKE_NOW');
  final shift = kDebugMode && fakeNow.isNotEmpty ? DateTime.parse(fakeNow).difference(DateTime.now()) : null;
  runApp(
    HaruSariApp(
      kv: kv,
      auth: SupabaseAuthService(kv),
      reminders: LocalReminders(iconAssetFor: routineIconAsset),
      ads: AdMobRewardAds(),
      manifest: manifest,
      // 개발 빌드: --dart-define=DEV_GIFTS=true / DEV_RICH=true 이면 서버 대역을 쓴다 (lib/data/dev_gift_remote.dart. 출시 빌드에는 없음)
      remoteFor: kDebugMode && (_devGifts || _devRich) ? (uid) => DevGiftRemote(uid, gifts: _devGifts, rich: _devRich) : SupabaseRemote.new,
      checkUpdate: () => fetchAppUpdate(kv),
      invites: invites,
      homeWidgets: HomeWidgets(),
      clock: shift == null ? null : () => DateTime.now().add(shift),
    ),
  );
}
