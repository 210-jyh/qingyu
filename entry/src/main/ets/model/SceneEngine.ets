export interface Sensor {
  name: string;
  unit: string;
  max: number;
  step: number;
}

export const SENSORS: Sensor[] = [
  { name: '温度', unit: '°C', max: 50, step: 1 },
  { name: '空气湿度', unit: '%RH', max: 100, step: 1 },
  { name: '光照', unit: 'lx', max: 100000, step: 500 }
];
export const DEVICES: string[] = ['排风扇', '雾化器', '补光灯'];
export const MAX_RULES: number = 10;
const MAX_LOGS: number = 20;

export interface Rule {
  id: number;
  name: string;
  sensor: number;
  atLeast: boolean;
  threshold: number;
  device: number;
  turnOn: boolean;
  enabled: boolean;
}

export interface SceneLog {
  id: number;
  time: number;
  title: string;
  detail: string;
}

export interface Snapshot {
  version: number;
  environment: number[];
  devices: boolean[];
  rules: Rule[];
  logs: SceneLog[];
  nextId: number;
}

export function initialScene(): Snapshot {
  return {
    version: 1,
    environment: [26, 62, 8500],
    devices: [false, false, false],
    rules: [
      { id: 1, name: '高温排风', sensor: 0, atLeast: true, threshold: 30, device: 0, turnOn: true, enabled: true },
      { id: 2, name: '干燥加湿', sensor: 1, atLeast: false, threshold: 45, device: 1, turnOn: true, enabled: true },
      { id: 3, name: '低光补光', sensor: 2, atLeast: false, threshold: 4000, device: 2, turnOn: true, enabled: true }
    ],
    logs: [],
    nextId: 4
  };
}

function integerBetween(value: number, min: number, max: number): boolean {
  return Number.isSafeInteger(value) && value >= min && value <= max;
}

function validEnvironment(values: number[]): boolean {
  return Array.isArray(values) && values.length === SENSORS.length &&
    values.every((value: number, index: number) => integerBetween(value, 0, SENSORS[index].max));
}

function validRule(rule: Rule): boolean {
  return !!rule && typeof rule.name === 'string' && rule.name.trim().length > 0 && rule.name.length <= 16 &&
    integerBetween(rule.sensor, 0, SENSORS.length - 1) && integerBetween(rule.threshold, 0, SENSORS[rule.sensor].max) &&
    integerBetween(rule.device, 0, DEVICES.length - 1) && typeof rule.atLeast === 'boolean' &&
    typeof rule.turnOn === 'boolean' && typeof rule.enabled === 'boolean';
}

export function restoreScene(text: string): Snapshot {
  const scene: Snapshot = JSON.parse(text) as Snapshot;
  if (!scene || scene.version !== 1 || !integerBetween(scene.nextId, 1, Number.MAX_SAFE_INTEGER) ||
    !validEnvironment(scene.environment) || !Array.isArray(scene.devices) || scene.devices.length !== DEVICES.length ||
    !scene.devices.every((value: boolean) => typeof value === 'boolean') ||
    !Array.isArray(scene.rules) || scene.rules.length > MAX_RULES ||
    !Array.isArray(scene.logs) || scene.logs.length > MAX_LOGS) {
    throw new Error('温室存档格式无效');
  }
  const ids: Set<number> = new Set<number>();
  for (const rule of scene.rules) {
    if (!validRule(rule) || !integerBetween(rule.id, 1, scene.nextId - 1) || ids.has(rule.id)) {
      throw new Error('存档中存在无效规则');
    }
    ids.add(rule.id);
  }
  for (const log of scene.logs) {
    if (!log || !integerBetween(log.id, 1, scene.nextId - 1) || ids.has(log.id) ||
      !Number.isFinite(log.time) || typeof log.title !== 'string' || typeof log.detail !== 'string') {
      throw new Error('存档中存在无效记录');
    }
    ids.add(log.id);
  }
  return scene;
}

export function condition(rule: Rule): string {
  const sensor: Sensor = SENSORS[rule.sensor];
  return sensor.name + (rule.atLeast ? ' ≥ ' : ' ≤ ') + rule.threshold + ' ' + sensor.unit;
}

export function action(rule: Rule): string {
  return (rule.turnOn ? '开启' : '关闭') + DEVICES[rule.device];
}

export class SceneEngine {
  private copy(scene: Snapshot): Snapshot {
    return {
      version: scene.version,
      environment: scene.environment.slice(),
      devices: scene.devices.slice(),
      rules: scene.rules.slice(),
      logs: scene.logs.slice(),
      nextId: scene.nextId
    };
  }

  private record(scene: Snapshot, time: number, title: string, detail: string): void {
    const log: SceneLog = { id: scene.nextId++, time: time, title: title, detail: detail };
    scene.logs.unshift(log);
    if (scene.logs.length > MAX_LOGS) {
      scene.logs.pop();
    }
  }

  evaluate(scene: Snapshot, values: number[], time: number): Snapshot {
    if (!validEnvironment(values)) {
      throw new Error('环境读数超出范围');
    }
    const next: Snapshot = this.copy(scene);
    next.environment = values.slice();
    const winners: Map<number, string> = new Map<number, string>();
    for (const rule of scene.rules) {
      const reading: number = values[rule.sensor];
      const matches: boolean = rule.atLeast ? reading >= rule.threshold : reading <= rule.threshold;
      if (!rule.enabled || !matches) {
        continue;
      }
      const detail: string = condition(rule) + '，实测 ' + reading + ' ' + SENSORS[rule.sensor].unit;
      const winner: string | undefined = winners.get(rule.device);
      if (winner !== undefined) {
        this.record(next, time, rule.name + ' · 跳过', detail + '。设备已由「' + winner + '」处理。');
        continue;
      }
      winners.set(rule.device, rule.name);
      const changed: boolean = next.devices[rule.device] !== rule.turnOn;
      next.devices[rule.device] = rule.turnOn;
      this.record(next, time, rule.name + (changed ? ' · 已执行' : ' · 状态已达'), detail + ' → ' + action(rule));
    }
    if (winners.size === 0) {
      this.record(next, time, '环境已更新', '当前模拟读数未命中任何启用规则。');
    }
    return next;
  }

  control(scene: Snapshot, device: number, enabled: boolean, time: number): Snapshot {
    if (!integerBetween(device, 0, DEVICES.length - 1) || typeof enabled !== 'boolean') {
      throw new Error('无效设备操作');
    }
    const next: Snapshot = this.copy(scene);
    next.devices[device] = enabled;
    this.record(next, time, DEVICES[device] + ' · 手动控制', enabled ? '已开启' : '已关闭');
    return next;
  }

  saveRule(scene: Snapshot, rule: Rule): Snapshot {
    if (!validRule(rule)) {
      throw new Error('请填写名称及范围内的整数阈值');
    }
    const index: number = scene.rules.findIndex((item: Rule) => item.id === rule.id);
    if (rule.id !== 0 && index < 0) {
      throw new Error('规则已不存在');
    }
    if (index < 0 && scene.rules.length >= MAX_RULES) {
      throw new Error('最多保存 10 条规则');
    }
    const next: Snapshot = this.copy(scene);
    const saved: Rule = {
      id: index < 0 ? next.nextId++ : rule.id, name: rule.name.trim(), sensor: rule.sensor,
      atLeast: rule.atLeast, threshold: rule.threshold, device: rule.device, turnOn: rule.turnOn, enabled: rule.enabled
    };
    if (index < 0) {
      next.rules.push(saved);
    } else {
      next.rules[index] = saved;
    }
    return next;
  }

  deleteRule(scene: Snapshot, id: number): Snapshot {
    const next: Snapshot = this.copy(scene);
    next.rules = scene.rules.filter((rule: Rule) => rule.id !== id);
    return next;
  }
}
