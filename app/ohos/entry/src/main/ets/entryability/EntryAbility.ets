import { FlutterAbility, FlutterEngine } from '@ohos/flutter_ohos';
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
