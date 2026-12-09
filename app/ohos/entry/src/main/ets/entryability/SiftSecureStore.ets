import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';

/// 用 HarmonyOS Asset Store Kit 保存模型配置。
/// 数据由系统加密后落盘，不进入应用私有目录的明文 JSON。
export class SiftSecureStore {
  private static readonly ALIAS = 'sift.key_store';
  private readonly encoder = new util.TextEncoder();
  private readonly decoder = util.TextDecoder.create('utf-8');

  private aliasBytes(): Uint8Array {
    return this.encoder.encodeInto(SiftSecureStore.ALIAS);
  }

  async read(): Promise<string | null> {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, this.aliasBytes());
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    const result = await asset.query(query);
    if (result.length === 0) {
      return null;
    }
    const secret = result[0].get(asset.Tag.SECRET);
    if (secret instanceof Uint8Array) {
      return this.decoder.decodeToString(secret);
    }
    return null;
  }

  async write(value: string): Promise<void> {
    const attributes: asset.AssetMap = new Map();
    attributes.set(asset.Tag.ALIAS, this.aliasBytes());
    attributes.set(asset.Tag.SECRET, this.encoder.encodeInto(value));
    attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
    attributes.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
    await asset.add(attributes);
  }

  async clear(): Promise<void> {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, this.aliasBytes());
    try {
      await asset.remove(query);
    } catch (_) {
      // 本来就没有记录时 remove 可能报 NOT_FOUND，清理流程不阻塞。
    }
  }
}
