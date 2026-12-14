import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Snapshot, initialScene, restoreScene } from '../model/SceneEngine';

const KEY: string = 'snapshot_v1';

export class SceneRepository {
  private context: common.Context;

  constructor(context: common.Context) {
    this.context = context;
  }

  private open(): Promise<preferences.Preferences> {
    return preferences.getPreferences(this.context, { name: 'green_threshold' });
  }

  async load(): Promise<Snapshot> {
    const store: preferences.Preferences = await this.open();
    const value: preferences.ValueType = await store.get(KEY, '');
    if (typeof value !== 'string') {
      throw new Error('温室存档类型无效');
    }
    return value === '' ? initialScene() : restoreScene(value);
  }

  async save(scene: Snapshot): Promise<void> {
    const store: preferences.Preferences = await this.open();
    const previous: preferences.ValueType = await store.get(KEY, '');
    await store.put(KEY, JSON.stringify(scene));
    try {
      await store.flush();
    } catch {
      await store.put(KEY, previous);
      throw new Error('本地存档写入失败');
    }
  }
}
