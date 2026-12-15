import { FlutterAbility, FlutterEngine } from '@ohos/flutter_ohos';
import window from '@ohos.window';
import { GeneratedPluginRegistrant } from '../plugins/GeneratedPluginRegistrant';
import MethodChannel, {
  MethodCallHandler,
  MethodResult
} from '@ohos/flutter_ohos/src/main/ets/plugin/common/MethodChannel';
import MethodCall from '@ohos/flutter_ohos/src/main/ets/plugin/common/MethodCall';
import { SiftSecureStore } from './SiftSecureStore';

const SECURE_STORE_CHANNEL = 'com.sift.sift/secure_store';

export default class EntryAbility extends FlutterAbility {
  private secureStore: SiftSecureStore = new SiftSecureStore();
  private secureChannel: MethodChannel | null = null;

  /// Sift 固定纸白浅色，主窗口一创建就把状态栏、手势条的前景色固定成深色，
  /// 和 Flutter 首帧后的 SystemChrome 对齐，避免中间出现一段反色。
  /// 注意：HarmonyOS 的启动窗口（S 图标那张）由系统配色决定，这里管不到。
  onWindowStageCreate(windowStage: window.WindowStage): void {
    super.onWindowStageCreate(windowStage);
    try {
      const mainWindow = windowStage.getMainWindowSync();
      mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#FBFBFD',
        statusBarContentColor: '#1D1D1F',
        navigationBarColor: '#FBFBFD',
        navigationBarContentColor: '#1D1D1F'
      }).catch(() => {
        // 设置失败就让 Flutter 首帧后的 SystemChrome 再兜一次。
      });
    } catch (error) {
      // 旧 SDK 拿不到主窗口时忽略，不阻断启动。
    }
  }

  configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    GeneratedPluginRegistrant.registerWith(flutterEngine)

    this.secureChannel = new MethodChannel(flutterEngine.getDartExecutor(), SECURE_STORE_CHANNEL);
    const handler: MethodCallHandler = {
      onMethodCall: (call: MethodCall, result: MethodResult): void => {
        if (call.method === 'read') {
          this.secureStore.read()
            .then((value: string | null) => result.success(value))
            .catch((error: Object) => result.error('READ_FAILED', String(error), null));
        } else if (call.method === 'write') {
          const value = call.argument('value') as string;
          this.secureStore.write(value)
            .then(() => result.success(true))
            .catch((error: Object) => result.error('WRITE_FAILED', String(error), null));
        } else if (call.method === 'clear') {
          this.secureStore.clear()
            .then(() => result.success(true))
            .catch((error: Object) => result.error('CLEAR_FAILED', String(error), null));
        } else {
          result.notImplemented();
        }
      }
    };
    this.secureChannel.setMethodCallHandler(handler);
  }
}
